import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';
import '../data/repository.dart';
import '../models/constants.dart';
import '../models/person.dart';
import '../services/excel_import_service.dart';
import '../services/format.dart';
import '../services/limit_service.dart';
import '../services/limits.dart';
import '../services/pro_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/pro_gate.dart';
import '../widgets/test_id.dart';
import 'event_detail_screen.dart';

/// 엑셀 장부 가져오기 (기획서 4-1): 안내 → 파일 고르기 → 미리보기 → (같은 이름 확인) → 저장 → 완료.
/// v1에서는 입구가 숨겨져 있다([kShowExcelImport], 테스트 메뉴 스위치로만 보임).
Future<void> openExcelImport(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => const ExcelImportScreen()));

/// ① 안내 화면: 가져올 수 있는 파일 / 없는 파일 + [파일 고르기]
class ExcelImportScreen extends ConsumerStatefulWidget {
  const ExcelImportScreen({super.key});

  /// 테스트에서 파일 고르기 대신 쓴다 (바이트, 파일 이름). null을 돌려주면 고르지 않은 것.
  @visibleForTesting
  static Future<(Uint8List, String)?> Function()? debugPick;

  @override
  ConsumerState<ExcelImportScreen> createState() => _ExcelImportScreenState();
}

class _ExcelImportScreenState extends ConsumerState<ExcelImportScreen> {
  bool _working = false;

  Future<(Uint8List, String)?> _pick() async {
    if (ExcelImportScreen.debugPick case final pick?) return pick();
    // 저장소 권한 없이 시스템 파일 선택창으로 .xlsx 하나
    final picked = await FilePicker.pickFiles(
        type: FileType.custom, allowedExtensions: const ['xlsx']);
    if (picked.isEmpty) return null;
    return (await picked.first.xFile.readAsBytes(), picked.first.name);
  }

  Future<void> _choose() async {
    if (_working) return;
    setState(() => _working = true);
    try {
      final file = await _pick();
      if (file == null || !mounted) return;
      final ledger = ExcelImportService.read(file.$1, file.$2);
      if (!mounted) return;
      await Navigator.push(
          context,
          MaterialPageRoute<void>(
              builder: (_) => ExcelImportPreviewScreen(ledger: ledger)));
    } on ExcelImportException catch (e) {
      if (mounted) await _alert(context, e.message);
    } catch (_) {
      if (mounted) await _alert(context, ExcelImportService.notOursMessage);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Widget _line(IconData icon, Color color, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: AppText.body.copyWith(height: 1.45))),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('엑셀 장부 가져오기')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.page, 8, AppSpacing.page, 32),
        children: [
          TestId('excel_import_guide', child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.closeCircle,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('가져올 수 있는 파일', style: AppText.label),
                const SizedBox(height: 10),
                _line(Icons.check_circle_outline, AppColors.success,
                    '행사 상세 > 공유 · 다운로드로 만든 엑셀(.xlsx)'),
                _line(Icons.cancel_outlined, AppColors.error,
                    '홈의 주고받은 내역 엑셀, 텍스트(글자) 공유는 가져올 수 없어요'),
                _line(Icons.info_outline, AppColors.icon,
                    '카톡 파일은 보관 기간이 지나면 받을 수 없으니 먼저 폰에 저장해 두세요'),
              ],
            ),
          )),
          const SizedBox(height: 24),
          SizedBox(
            height: AppSpacing.receptionButton,
            child: TestId('btn_excel_pick', child: FilledButton.icon(
              onPressed: _working ? null : _choose,
              icon: const Icon(Icons.folder_open),
              label: const Text('파일 고르기'),
            )),
          ),
        ],
      ),
    );
  }
}

Future<void> _alert(BuildContext context, String message) => showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('확인')),
        ],
      ),
    );

/// ② 미리보기: 파일 · 행사 정보(이름 · 날짜 고칠 수 있음) · 합계 · 손님 일부 · 한도 안내 · [가져오기]
class ExcelImportPreviewScreen extends ConsumerStatefulWidget {
  const ExcelImportPreviewScreen({super.key, required this.ledger});
  final ImportedLedger ledger;

  @override
  ConsumerState<ExcelImportPreviewScreen> createState() =>
      _ExcelImportPreviewScreenState();
}

class _ExcelImportPreviewScreenState
    extends ConsumerState<ExcelImportPreviewScreen> {
  late final _title = TextEditingController(text: widget.ledger.title);
  late DateTime _date = widget.ledger.date;
  bool _working = false;

  /// 지금 사람 수 · 내 행사 수 · 사람 탭에 이미 있는 손님 이름
  ({int people, int myEvents, Map<String, List<PersonSummary>> same})? _state;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final repo = ref.read(repositoryProvider);
    final state = (
      people: await repo.countPeople(),
      myEvents: await repo.countMyEvents(),
      same: await repo.peopleNamed(widget.ledger.distinctNames.toSet()),
    );
    if (mounted) setState(() => _state = state);
  }

  ImportedLedger get _ledger => widget.ledger.copyWith(
      title: _title.text.trim().isEmpty ? widget.ledger.title : _title.text.trim(),
      date: _date);

  /// 같은 이름을 모두 '같은 사람'으로 볼 때 새로 생길 사람 수
  int get _newPeople => widget.ledger.distinctNames
      .where((n) => !(_state?.same.containsKey(n) ?? false))
      .length;

  /// 무료 한도에 걸리는 이유 (없으면 null)
  String? _limitMessage(bool isPro) {
    final s = _state;
    if (isPro || s == null) return null;
    if (s.myEvents >= FreeLimits.myEvents) {
      return '무료는 내 행사 ${FreeLimits.myEvents}개까지예요';
    }
    if (s.people + _newPeople > FreeLimits.people) {
      final room = (FreeLimits.people - s.people).clamp(0, FreeLimits.people);
      return '무료는 사람 ${FreeLimits.people}명까지라 지금 $room명만 더 넣을 수 있어요';
    }
    return null;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1950),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  /// [프로로 n명 모두 가져오기]: 결제 화면 → 구매하면 바로 이어서 가져오기, 닫으면 미리보기 그대로
  Future<void> _upgradeThenImport() async {
    if (!await showPaywall(context, ref)) return;
    if (mounted) await _import();
  }

  Future<void> _import() async {
    if (_working) return;
    setState(() => _working = true);
    try {
      await _importOnce();
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _importOnce() async {
    final repo = ref.read(repositoryProvider);
    final ledger = _ledger;
    // 같은 장부를 두 번 가져오지 않게
    final already = await repo.findImportedEvent(ledger.importKeyFor(ledger.title));
    if (!mounted) return;
    if (already != null) {
      final when = already.importedAt;
      final open = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('이미 가져온 장부예요'),
          content: Text(when == null
              ? "'${already.event.title}'으로 가져왔어요"
              : "'${already.event.title}'으로 ${when.month}월 ${when.day}일에 가져왔어요"),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('닫기')),
            FilledButton(
                key: const ValueKey('btn_import_open_existing'),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('장부 보기')),
          ],
        ),
      );
      if (open == true && mounted) {
        await Navigator.push(
            context,
            MaterialPageRoute<void>(
                builder: (_) => EventDetailScreen(eventId: already.event.id!)));
      }
      return;
    }

    // 사람 탭에 같은 이름이 있으면 '같은 이름 확인'
    final same = _state?.same ?? await repo.peopleNamed(ledger.distinctNames.toSet());
    final linkTo = <String, int>{};
    final review = <String>{};
    if (same.isNotEmpty) {
      if (!mounted) return;
      final choice = await Navigator.push<Map<String, bool>>(
          context,
          MaterialPageRoute(
              builder: (_) => ExcelImportSameNameScreen(same: same)));
      if (choice == null || !mounted) return;
      for (final e in same.entries) {
        if (choice[e.key] ?? true) {
          linkTo[e.key] = e.value.first.person.id!;
        } else {
          review.add(e.key);
        }
      }
    }
    if (!mounted) return;

    // 저장 (한 번에). 저장 직전에 한도를 한 번 더 본다(안전장치)
    final isPro = ref.read(isProProvider);
    Future<({int eventId, int added, int linked})> save(bool limited) =>
        repo.importLedger(ledger,
            title: ledger.title,
            linkTo: linkTo,
            reviewNames: review,
            maxMyEvents: limited ? LimitService.myEventSaveLimit(ref) : null,
            maxPeople: limited ? FreeLimits.people : null);
    ({int eventId, int added, int linked})? result;
    try {
      result = await save(!isPro);
    } on MyEventLimitReached {
      if (!mounted || !await showPaywall(context, ref)) return;
      result = await save(false);
    } on PeopleLimitReached {
      if (!mounted || !await showPaywall(context, ref)) return;
      result = await save(false);
    } catch (_) {
      if (mounted) showSnack(context, '가져오지 못했어요. 다시 시도해 주세요');
      return;
    }
    ref.refreshData();
    if (!mounted) return;
    await Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
            builder: (_) => ExcelImportDoneScreen(
                ledger: ledger,
                eventId: result!.eventId,
                added: result.added,
                linked: result.linked)));
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.ledger;
    final isPro = ref.watch(isProProvider);
    final limit = _limitMessage(isPro);
    final shown = l.guests.take(3).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('가져올 장부 확인')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.page, 4, AppSpacing.page, 32),
        children: [
          Row(children: [
            const Icon(Icons.description_outlined, size: 18, color: AppColors.textSub),
            const SizedBox(width: 6),
            Expanded(
              child: TestId('import_file_name',
                  child: Text(l.fileName, style: AppText.sub,
                      maxLines: 1, overflow: TextOverflow.ellipsis)),
            ),
          ]),
          const SizedBox(height: 16),
          TestId('import_title', child: TextField(
            controller: _title,
            style: AppText.receptionName,
            decoration: const InputDecoration(labelText: '행사 이름'),
          )),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: Text(
                [
                  l.type,
                  formatDate(_date),
                  if (l.operatorName.isNotEmpty) '적은 사람 ${l.operatorName}',
                ].join(' · '),
                style: AppText.sub,
              ),
            ),
            TestId('import_date', child: TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: _pickDate,
              child: const Text('날짜 고치기', style: AppText.link),
            )),
          ]),
          const SizedBox(height: 16),
          const AppDivider(),
          const SizedBox(height: 16),
          TestId('import_total', child: Text('${l.count}명 · ${formatWon(l.total)}',
              style: AppText.summaryAmount.copyWith(color: AppColors.received))),
          const SizedBox(height: 8),
          for (final (side, n, sum) in l.sideTotals)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text('$side $n명 · ${formatWon(sum)}', style: AppText.body),
            ),
          if (l.mealTicketEnabled)
            Text('식권 ${l.mealTickets}장', style: AppText.sub),
          if (l.methodEnabled)
            Text(
                '현금 ${formatWon(l.totalFor(ReceptionDefaults.cash))} · '
                '계좌 ${formatWon(l.totalFor(ReceptionDefaults.transfer))}',
                style: AppText.sub),
          const SizedBox(height: 16),
          const AppDivider(),
          const SizedBox(height: 12),
          for (final g in shown)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Expanded(child: Text(g.name, style: AppText.listName)),
                Text(signedWon(g.amount, isSent: false),
                    style: AppText.listAmount.copyWith(color: AppColors.received)),
              ]),
            ),
          if (l.count > shown.length)
            Text('외 ${l.count - shown.length}명', style: AppText.sub),
          if (l.unreadable > 0) ...[
            const SizedBox(height: 8),
            TestId('import_unreadable', child: Text('읽지 못한 줄 ${l.unreadable}개',
                style: AppText.sub.copyWith(color: AppColors.freeWarn))),
          ],
          const SizedBox(height: 20),
          const Text("'내 행사'로 저장되고 손님이 사람 탭에 들어가요.", style: AppText.body),
          const SizedBox(height: 16),
          if (limit != null) ...[
            TestId('import_limit', child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.freeWarnSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(limit,
                  style: AppText.sub.copyWith(
                      color: AppColors.freeWarn, fontWeight: FontWeight.w500)),
            )),
            const SizedBox(height: 12),
            SizedBox(
              height: AppSpacing.receptionButton,
              child: TestId('btn_import_pro', child: FilledButton(
                onPressed: _working ? null : _upgradeThenImport,
                child: Text('프로로 ${l.count}명 모두 가져오기'),
              )),
            ),
          ] else
            SizedBox(
              height: AppSpacing.receptionButton,
              child: TestId('btn_import', child: FilledButton(
                onPressed: _working || _state == null ? null : _import,
                child: const Text('가져오기'),
              )),
            ),
        ],
      ),
    );
  }
}

/// ③ 같은 이름 확인: 사람 탭에 같은 이름이 있는 손님마다 [같은 사람 | 다른 사람] (기본 같은 사람).
/// 돌려주는 값: 이름 → 같은 사람이면 true. 뒤로 가면 null.
class ExcelImportSameNameScreen extends StatefulWidget {
  const ExcelImportSameNameScreen({super.key, required this.same});
  final Map<String, List<PersonSummary>> same;

  @override
  State<ExcelImportSameNameScreen> createState() =>
      _ExcelImportSameNameScreenState();
}

class _ExcelImportSameNameScreenState extends State<ExcelImportSameNameScreen> {
  late final Map<String, bool> _same = {for (final n in widget.same.keys) n: true};

  @override
  Widget build(BuildContext context) {
    final names = widget.same.keys.toList()..sort();
    return Scaffold(
      appBar: AppBar(title: const Text('같은 이름 확인')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.page, 4, AppSpacing.page, 8),
            child: Text(
                '사람 탭에 같은 이름이 ${names.length}명 있어요. 같은 사람이면 기록이 한 사람에게 모여요.',
                style: AppText.body.copyWith(height: 1.45)),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: names.length,
              separatorBuilder: (_, _) => const AppDivider(indent: AppSpacing.page),
              itemBuilder: (_, i) {
                final name = names[i];
                final p = widget.same[name]!.first;
                return TestId('same_name_$name', child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.page, vertical: AppSpacing.item),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: AppText.listName),
                      const SizedBox(height: 2),
                      Text(
                          '${p.person.relation} · 보냄 ${formatWon(p.sentTotal)} · 받음 ${formatWon(p.receivedTotal)}',
                          style: AppText.sub),
                      const SizedBox(height: 8),
                      SegmentedButton<bool>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: true, label: Text('같은 사람')),
                          ButtonSegment(value: false, label: Text('다른 사람')),
                        ],
                        selected: {_same[name]!},
                        onSelectionChanged: (s) =>
                            setState(() => _same[name] = s.first),
                      ),
                    ],
                  ),
                ));
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.page, 8, AppSpacing.page, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: AppSpacing.receptionButton,
                    child: TestId('btn_same_import', child: FilledButton(
                      onPressed: () => Navigator.pop(context, _same),
                      child: const Text('가져오기'),
                    )),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 48,
                    child: TestId('btn_same_all_different', child: OutlinedButton(
                      onPressed: () => Navigator.pop(
                          context, {for (final n in _same.keys) n: false}),
                      child: const Text('모두 다른 사람으로'),
                    )),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ④ 완료: 초록 체크 + "가져왔어요" + 행사 · 인원 · 총액 + 추가 · 연결 인원 + [장부 보기] [홈으로]
class ExcelImportDoneScreen extends ConsumerWidget {
  const ExcelImportDoneScreen({
    super.key,
    required this.ledger,
    required this.eventId,
    required this.added,
    required this.linked,
  });
  final ImportedLedger ledger;
  final int eventId;
  final int added;
  final int linked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 40),
            Center(
              child: Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                    color: AppColors.menuReceiveSoft, shape: BoxShape.circle),
                child: const Icon(Icons.check, size: 40, color: AppColors.success),
              ),
            ),
            const SizedBox(height: 16),
            const Text('가져왔어요', textAlign: TextAlign.center, style: AppText.appTitle),
            const SizedBox(height: 12),
            Text(ledger.title, textAlign: TextAlign.center, style: AppText.sectionTitle),
            const SizedBox(height: 4),
            TestId('import_done_total', child: Text(
                '${ledger.count}명 · ${formatWon(ledger.total)}',
                textAlign: TextAlign.center,
                style: AppText.body.copyWith(color: AppColors.received))),
            const SizedBox(height: 8),
            TestId('import_done_people', child: Text(
                '사람 탭에 $added명 추가, $linked명은 기존 사람에 연결',
                textAlign: TextAlign.center,
                style: AppText.sub)),
            const Spacer(),
            SizedBox(
              height: AppSpacing.receptionButton,
              child: TestId('btn_import_open', child: FilledButton(
                onPressed: () => Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute<void>(
                        builder: (_) => EventDetailScreen(eventId: eventId)),
                    (r) => r.isFirst),
                child: const Text('장부 보기'),
              )),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 48,
              child: TestId('btn_import_home', child: OutlinedButton(
                onPressed: () {
                  ref.read(tabRequestProvider.notifier).go(AppTabs.home);
                  Navigator.popUntil(context, (r) => r.isFirst);
                },
                child: const Text('홈으로'),
              )),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
