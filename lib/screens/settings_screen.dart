import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database_helper.dart';
import '../data/dummy_data.dart';
import '../data/providers.dart';
import '../data/sample_data.dart';
import '../services/app_config.dart';
import '../services/auto_backup_service.dart';
import '../services/backup_service.dart';
import '../services/format.dart';
import '../services/notification_permission.dart';
import '../services/notification_service.dart';
import '../services/pro_service.dart';
import '../services/purchase_service.dart';
import '../services/settings_service.dart';
import '../services/support_links.dart';
import '../services/limit_service.dart';
import '../theme/app_theme.dart';
import '../widgets/test_id.dart';
import '../widgets/common.dart';
import '../widgets/pro_gate.dart';
import '../widgets/screen_coach.dart';
import 'help_screen.dart';
import 'restore_prompt.dart';

final _appVersionProvider =
    FutureProvider<String>((ref) => SupportLinks.appVersion());

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _backup = BackupService(DatabaseHelper.instance);
  bool _working = false;

  @override
  void initState() {
    super.initState();
    // 알림 줄의 켜짐 / 꺼짐을 지금 상태로 (휴대폰 설정에서 바꾸고 돌아오면 MainShell이 다시 확인)
    Future.microtask(
        () => ref.read(notificationPermissionProvider.notifier).refresh());
  }

  Future<void> _run(Future<void> Function() task) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      await task();
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _makeBackup() => _run(() async {
        try {
          final shared = await _backup.createAndShareBackup();
          if (shared) {
            await ref.read(lastBackupProvider.notifier).markNow();
            if (mounted) showSnack(context, '백업 파일을 만들었어요. 안전한 곳에 꼭 보관하세요.');
          }
        } catch (e) {
          if (mounted) showSnack(context, '백업 파일을 만들지 못했어요: $e');
        }
      });

  Future<void> _restore() => _run(() async {
        try {
          final path = await _backup.pickAndValidate();
          if (path == null || !mounted) return;
          final ok = await confirmDialog(context,
              title: '백업에서 복원',
              message: '현재 기록이 백업 파일 내용으로 바뀝니다.\n계속할까요?',
              okText: '복원',
              destructive: true);
          if (!ok) return;
          await restoreBackupFile(ref, _backup, path);
          if (mounted) showSnack(context, '복원했어요.');
        } on FormatException catch (e) {
          if (mounted) {
            await showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('복원할 수 없어요'),
                content: Text('${e.message}\n\n기존 기록은 그대로 남아 있어요.'),
                actions: [
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('확인')),
                ],
              ),
            );
          }
        } catch (e) {
          if (mounted) showSnack(context, '복원 중 오류가 났어요: $e');
        }
      });

  @override
  Widget build(BuildContext context) {
    final lastBackup = ref.watch(lastBackupProvider);
    final pro = ref.watch(proProvider);
    final purchase = ref.watch(purchaseProvider);
    final version = ref.watch(_appVersionProvider).value ?? '';

    ref.listen(purchaseProvider, (prev, next) {
      if (next.message != null && next.messageId != prev?.messageId) {
        showSnack(context, next.message!);
      }
    });

    return Scaffold(
      appBar: AppBar(title: const Text('설정')),
      body: AbsorbPointer(
        absorbing: _working,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            if (_working) const LinearProgressIndicator(),
            const SectionTitle('백업 · 복원'),
            TestId('btn_backup_file', child: ListTile(
              leading: const Icon(Icons.cloud_upload_outlined, size: 24),
              title: const Text('백업 파일 만들기'),
              subtitle: Text(lastBackup == null
                  ? '아직 백업한 적이 없어요\n카카오톡 "나에게 보내기" 등으로 보관하세요'
                  : '마지막 백업: ${formatDate(lastBackup)}'),
              isThreeLine: lastBackup == null,
              onTap: _makeBackup,
            )),
            TestId('btn_restore_file', child: ListTile(
              leading: const Icon(Icons.restore, size: 24),
              title: const Text('백업에서 복원'),
              subtitle: const Text('새 폰에서 백업 파일을 골라 불러와요'),
              onTap: _restore,
            )),
            _autoBackupTile(),
            // 구글 자동 백업(안드로이드 자동 백업) 안내는 테스트 전이라 v1에서 뺐다(추가 X, 출시 전 재검토)
            const SizedBox(height: 12),
            const AppDivider(),
            const SectionTitle('프로'),
            ListTile(
              leading: Icon(
                  pro.isPro ? Icons.workspace_premium : Icons.lock_open,
                  size: 24,
                  color: pro.isPro ? AppColors.primary : null),
              title: Text(pro.isPro ? '프로 사용 중' : '프로 평생 이용권'),
              subtitle: Text(pro.isPro
                  ? '모든 기능을 쓸 수 있어요. 감사합니다!'
                  : '${purchase.priceText} · 한 번 결제로 평생 사용'),
              onTap: pro.isPro ? null : () => showPaywall(context, ref),
            ),
            TestId('btn_restore_purchase', child: ListTile(
              leading: const Icon(Icons.replay, size: 24),
              title: const Text('구매 복원'),
              subtitle: const Text('폰을 바꿨다면 눌러 주세요'),
              onTap: purchase.busy
                  ? null
                  : () => ref.read(purchaseProvider.notifier).restore(),
            )),
            const SizedBox(height: 12),
            const AppDivider(),
            const SectionTitle('기타'),
            _notificationTile(),
            TestId('btn_help_menu', child: ListTile(
              leading: const Icon(Icons.help_outline, size: 24),
              title: const Text('사용 방법'),
              subtitle: const Text('가이드와 화면별 도움말을 다시 봐요'),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute<void>(builder: (_) => const HelpScreen())),
            )),
            TestId('btn_privacy', child: ListTile(
              leading: const Icon(Icons.privacy_tip_outlined, size: 24),
              title: const Text('개인정보처리방침'),
              subtitle: const Text('모든 기록은 이 폰에만 저장돼요'),
              onTap: () => SupportLinks.openPrivacyPolicy(context),
            )),
            TestId('btn_contact', child: ListTile(
              leading: const Icon(Icons.mail_outline, size: 24),
              title: const Text('문의하기'),
              subtitle: const Text(kSupportEmail),
              onTap: () => SupportLinks.openSupportMail(context),
            )),
            TestId('btn_licenses', child: ListTile(
              leading: const Icon(Icons.description_outlined, size: 24),
              title: const Text('오픈소스 라이선스'),
              onTap: () => showLicensePage(
                context: context,
                applicationName: '경조사 장부',
                applicationVersion: version,
              ),
            )),
            TestId('settings_version', child: ListTile(
              leading: const Icon(Icons.info_outline, size: 24),
              title: const Text('앱 버전'),
              trailing: Text(version, style: AppText.sub),
            )),
            if (AppConfig.devToolsEnabled) ..._devTools(pro),
          ],
        ),
      ),
    );
  }

  /// 알림: 켜짐 / 꺼짐 + [설정 열기](휴대폰 설정의 이 앱 알림 화면)
  Widget _notificationTile() {
    final on = ref.watch(notificationPermissionProvider);
    return TestId('settings_notification', child: ListTile(
      leading: Icon(
          on ? Icons.notifications_outlined : Icons.notifications_off_outlined,
          size: 24),
      title: const Text('알림'),
      subtitle: Text(on ? '켜짐 · 일정마다 고른 날짜와 시간에 알려드려요' : '꺼짐 · 행사 알림을 받을 수 없어요'),
      trailing: TestId('btn_notification_settings', child: TextButton(
        onPressed: openNotificationSettings,
        child: const Text('설정 열기'),
      )),
    ));
  }

  Widget _autoBackupTile() {
    final auto = ref.watch(autoBackupProvider);
    final supported = ref.watch(autoBackupSupportedProvider).value ?? true;
    final last = auto.lastAt;
    final String status;
    if (!supported) {
      status = 'Android 10 이상에서 쓸 수 있어요. 위의 백업 파일 만들기를 이용해 주세요.';
    } else if (!auto.enabled) {
      status = '꺼져 있어요';
    } else if (auto.failed) {
      status = '마지막 자동 백업에 실패했어요. 다음 저장 때 다시 시도해요.';
    } else if (last == null) {
      status = '기록을 저장하면 자동으로 백업해요';
    } else {
      status = '마지막 자동 백업: ${formatShortDate(last)} ${formatTime(last)}';
    }
    return TestId('switch_auto_backup', child: SwitchListTile(
      secondary: const Icon(Icons.save_alt, size: 24),
      title: const Text('자동 백업', style: AppText.listName),
      subtitle: Text('$status\n'
          '다운로드/경조사장부 폴더에 최근 7개를 보관해요. 다른 앱에서도 파일이 보일 수 있어요.'),
      isThreeLine: true,
      value: supported && auto.enabled,
      onChanged: supported
          ? (v) => ref.read(autoBackupProvider.notifier).setEnabled(v)
          : null,
    ));
  }

  /// flutter run과 테스트용 APK에서만 보이는 테스트 도구 ([AppConfig.devToolsEnabled])
  List<Widget> _devTools(ProState pro) => [
        const SizedBox(height: 12),
        const AppDivider(),
        TestId('test_menu', child: const SectionTitle('테스트 전용 (출시 전 제거)')),
        TestId('test_limit_status', child: ListTile(
          leading: const Icon(Icons.fact_check_outlined, size: 24),
          title: const Text('무료 한도 상태'),
          subtitle: Text(ref.watch(limitStatusProvider).value?.summary ?? '확인 중…'),
          isThreeLine: true,
        )),
        TestId('test_ispro', child: SwitchListTile(
          secondary: const Icon(Icons.science_outlined, size: 24),
          title: const Text('isPro 켜기/끄기 (테스트)', style: AppText.listName),
          subtitle: Text(pro.devOverride == null
              ? '실제 구매 상태 사용 중'
              : '테스트 값 사용 중 · 아래 [isPro 테스트 값 해제]로 되돌리기'),
          value: pro.isPro,
          onChanged: (v) => ref.read(proProvider.notifier).setDevOverride(v),
        )),
        // 엑셀 장부 가져오기(4-1): v1은 숨김(kShowExcelImport = false). 이 스위치로만 입구를 켜서 확인
        TestId('test_excel_import', child: SwitchListTile(
          secondary: const Icon(Icons.upload_file_outlined, size: 24),
          title: const Text('엑셀 가져오기 보이기', style: AppText.listName),
          subtitle: const Text('행사 탭에 \'가져오기\' · 빈 화면 안내가 보여요 (출시 버전은 꺼짐)'),
          value: ref.watch(showExcelImportProvider),
          onChanged: (v) =>
              ref.read(showExcelImportProvider.notifier).setDevOverride(v),
        )),
        TestId('test_dummy_data', child: SwitchListTile(
          secondary: const Icon(Icons.groups_outlined, size: 24),
          title: const Text('더미데이터 추가', style: AppText.listName),
          subtitle: const Text('켜면 사람 · 행사 · 보내고 받은 기록을 50개씩 넣어요. 끄면 이것만 지워요'),
          value: ref.watch(hasDummyDataProvider).value ?? false,
          onChanged: (on) => _run(() async {
            final repo = ref.read(repositoryProvider);
            if (on) {
              await insertDummyData(repo);
            } else {
              await repo.deleteDummyData();
            }
            ref.refreshData();
            if (mounted) {
              showSnack(context, on ? '더미 데이터를 넣었어요.' : '더미 데이터를 지웠어요.');
            }
          }),
        )),
        TestId('test_sample_data', child: ListTile(
          leading: const Icon(Icons.dataset_outlined, size: 24),
          title: const Text('샘플 데이터 넣기'),
          subtitle: const Text('사람 5명, 내역 10개'),
          onTap: () => _run(() async {
            await insertSampleData(ref.read(repositoryProvider));
            ref.refreshData();
            if (mounted) showSnack(context, '샘플 데이터를 넣었어요.');
          }),
        )),
        TestId('test_auto_backup_now', child: ListTile(
          leading: const Icon(Icons.download_for_offline_outlined, size: 24),
          title: const Text('자동 백업 새 파일 만들기'),
          subtitle: const Text('다운로드 > 경조사장부에 새 파일을 하나 더 만들어요. 8번 만들면 최근 7개만 남는지 확인'),
          onTap: () => _run(() async {
            final saved =
                await ref.read(autoBackupProvider.notifier).backupNowAsNewFile();
            if (mounted) {
              showSnack(context, saved == null ? '자동 백업을 만들지 못했어요.' : '만들었어요: $saved');
            }
          }),
        )),
        TestId('test_notify', child: ListTile(
          leading: const Icon(Icons.notifications_active_outlined, size: 24),
          title: const Text('알림 테스트 (1분 뒤)'),
          onTap: () async {
            if (!await askNotificationPermission(context, ref)) return;
            await NotificationService.instance.showTest();
          },
        )),
        TestId('test_reset_guide', child: ListTile(
          leading: const Icon(Icons.replay_circle_filled_outlined, size: 24),
          title: const Text('가이드 다시 보기 초기화'),
          subtitle: const Text('앱을 다시 켜면 첫 실행 가이드와 화면별 도움말이 보여요'),
          onTap: () async {
            await ref.read(onboardingSeenProvider.notifier).reset();
            await resetCoachMarks(ref.read(prefsProvider));
            if (mounted) showSnack(context, '앱을 다시 켜면 가이드가 보여요.');
          },
        )),
        ListTile(
          leading: const Icon(Icons.restart_alt, size: 24),
          title: const Text('isPro 테스트 값 해제'),
          onTap: () => ref.read(proProvider.notifier).setDevOverride(null),
        ),
      ];
}
