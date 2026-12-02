import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';
import '../models/constants.dart';
import '../models/person.dart';
import '../services/format.dart';
import '../services/limits.dart';
import '../services/pro_service.dart';
import '../theme/app_theme.dart';
import '../widgets/test_id.dart';
import '../widgets/pro_gate.dart';
import '../widgets/free_people_warning.dart';
import '../widgets/common.dart';
import '../widgets/person_form_sheet.dart';
import '../widgets/coach_mark.dart';
import '../widgets/screen_coach.dart';
import '../widgets/settings_button.dart';
import 'person_detail_screen.dart';

class PeopleScreen extends ConsumerStatefulWidget {
  const PeopleScreen({super.key});

  @override
  ConsumerState<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends ConsumerState<PeopleScreen> {
  final _search = TextEditingController();
  String? _relation; // null = 전체

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<PersonSummary> _filter(List<PersonSummary> all) {
    final q = _search.text.trim();
    return all.where((s) {
      if (_relation != null && s.person.relation != _relation) return false;
      if (q.isEmpty) return true;
      return s.person.name.contains(q) ||
          (s.person.phone ?? '').replaceAll('-', '').contains(q.replaceAll('-', '')) ||
          (s.person.memo ?? '').contains(q);
    }).toList();
  }

  Future<void> _add() async {
    final id = await showPersonForm(context, ref);
    if (id != null && mounted) {
      await Navigator.push(context,
          MaterialPageRoute<void>(builder: (_) => PersonDetailScreen(personId: id)));
    }
  }

  /// 칩 아래 · 목록 위 제목 줄: '전체 n명'(무료면 '· 무료 50명까지' + 얇은 막대) / '가족 n명' /
  /// '검색 결과 n명', 오른쪽 [+ 추가]. 프로여도 인원은 늘 보인다.
  /// 칩 아래 · 목록 위 제목 줄: '전체 n명'(무료면 '· 무료 50명까지') / '가족 n명' / '검색 결과 n명',
  /// 오른쪽 [+ 추가]. 무료면 그 아래 얇은 막대(전체 인원 기준, 칩 · 검색과 상관없이).
  /// 남은 인원이 [kFreePeopleWarnRemaining]명 이하면(40명부터) 막대를 주황으로 바꾸고
  /// 막대 아래에 "무료로 n명 더 적을 수 있어요" + [프로 보기] (추가 AG). 프로는 인원만.
  Widget _countHeader(List<PersonSummary> all, {required bool isPro}) {
    final searching = _search.text.trim().isNotEmpty;
    final label = searching ? '검색 결과' : (_relation ?? '전체');
    final count = searching || _relation != null ? _filter(all).length : all.length;
    final showFreeLabel = !isPro && !searching && _relation == null;
    final remaining =
        (FreeLimits.people - all.length).clamp(0, FreeLimits.people);
    final warn = !isPro && remaining <= kFreePeopleWarnRemaining;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.page, 4, 12, 0),
          child: Row(
            children: [
              TestId('people_count', child: Text('$label $count명',
                  style: AppText.sectionTitle)),
              if (showFreeLabel) ...[
                const SizedBox(width: 6),
                const Expanded(
                  child: Text('· 무료 ${FreeLimits.people}명까지',
                      style: AppText.sub, overflow: TextOverflow.ellipsis),
                ),
              ] else
                const Spacer(),
              TestId('btn_add_person', child: TextButton(
                style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 12)),
                onPressed: _add,
                child: const Text('+ 추가', style: AppText.link),
              )),
            ],
          ),
        ),
        if (!isPro)
          Padding(
            padding: EdgeInsets.fromLTRB(
                AppSpacing.page, 0, AppSpacing.page, warn ? 0 : 12),
            child: TestId('people_limit_bar', selected: warn, child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: (all.length / FreeLimits.people).clamp(0.0, 1.0),
                minHeight: 4,
                color: warn ? AppColors.freeWarn : AppColors.primary,
                backgroundColor: AppColors.divider,
              ),
            )),
          ),
        if (warn)
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.page, 0, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: TestId('people_free_remaining', child: Text(
                    freePeopleWarningText(remaining),
                    style: AppText.sub.copyWith(
                        fontSize: 12, color: AppColors.freeWarn),
                  )),
                ),
                TestId('btn_people_free_pro', child: TextButton(
                  style: TextButton.styleFrom(
                      minimumSize: const Size(48, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 12)),
                  onPressed: () => showPaywall(context, ref),
                  child: const Text('프로 보기', style: AppText.link),
                )),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final people = ref.watch(peopleSummariesProvider);
    final isPro = ref.watch(isProProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('사람'),
        actions: [
          const HelpButton(screen: CoachScreen.people),
          const SettingsButton(),
          SettingsButton.trailingGap,
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.page, 4, AppSpacing.page, 4),
            child: CoachTarget(
              spot: CoachSpot.peopleSearch,
              child: TestId('people_search', child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: '이름, 전화번호, 메모 검색',
                prefixIcon: const Icon(Icons.search, color: AppColors.icon),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(_search.clear),
                      ),
              ),
            )),
            ),
          ),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
              children: [
                for (final r in [null, ...Relations.all])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: TestId('people_filter_${r ?? '전체'}', child: ChoiceChip(
                      showCheckmark: false,
                      label: Text(r ?? '전체'),
                      selected: _relation == r,
                      onSelected: (_) => setState(() => _relation = r),
                    )),
                  ),
              ],
            ),
          ),
          _countHeader(people.value ?? const [], isPro: isPro),
          const AppDivider(),
          Expanded(
            child: AsyncBody(
              value: people,
              builder: (all) {
                final list = _filter(all);
                if (all.isEmpty) {
                  return const Center(
                      child: EmptyView(
                          icon: Icons.people_outline,
                          message: '축의금 · 부의금을 주고받은 사람이\n여기에 모여요'));
                }
                if (list.isEmpty) {
                  return const Center(
                      child: EmptyView(
                          icon: Icons.search_off, message: '찾는 사람이 없어요.'));
                }
                return ListView.separated(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: list.length,
                  separatorBuilder: (_, _) =>
                      const AppDivider(indent: AppSpacing.page),
                  itemBuilder: (_, i) => i == 0
                      ? CoachTarget(
                          spot: CoachSpot.peopleCard,
                          child: _PersonRow(summary: list[i]))
                      : _PersonRow(summary: list[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.summary});
  final PersonSummary summary;

  @override
  Widget build(BuildContext context) {
    final p = summary.person;
    return TestId('people_item_${p.name}', child: InkWell(
      onTap: () => Navigator.push(context,
          MaterialPageRoute<void>(builder: (_) => PersonDetailScreen(personId: p.id!))),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.page, vertical: AppSpacing.item + 2),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Flexible(
                        child: Text(p.name,
                            style: AppText.listName,
                            overflow: TextOverflow.ellipsis)),
                    const SizedBox(width: 6),
                    Text(p.relation, style: AppText.sub),
                    // 엑셀 장부 가져오기에서 같은 이름을 '다른 사람'으로 가져온 사람 (4-1)
                    if (p.needsReview) ...[
                      const SizedBox(width: 6),
                      TestId('person_needs_review', child: Text('확인 필요',
                          style: AppText.sub.copyWith(
                              fontSize: 12, color: AppColors.freeWarn,
                              fontWeight: FontWeight.w700))),
                    ],
                  ]),
                  const SizedBox(height: 2),
                  Text(
                    '보냄 ${formatWon(summary.sentTotal)} · 받음 ${formatWon(summary.receivedTotal)}',
                    style: AppText.sub,
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.divider),
          ],
        ),
      ),
    ));
  }
}
