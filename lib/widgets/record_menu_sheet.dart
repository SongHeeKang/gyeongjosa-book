import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../screens/event_form_screen.dart';
import '../screens/pick_event_screen.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';
import '../widgets/test_id.dart';
import 'coach_mark.dart';
import 'common.dart';
import 'person_picker_sheet.dart';
import 'screen_coach.dart';

enum _RecordAction { sent, schedule, received, help }

/// 기록하기 메뉴: 연필 버튼 위로 카드 4개가 펼쳐지고, 고르면 해당 화면으로 간다.
/// 맨 아래 '도움말'은 메뉴를 닫고 연필 버튼을 누른 탭의 도움말([helpScreen])을 바로 보여준다.
/// [onClosed]는 메뉴가 닫힐 때(화면 이동 전에) 불린다.
Future<void> showRecordMenu(BuildContext context, WidgetRef ref,
    {required CoachScreen helpScreen, VoidCallback? onClosed}) async {
  final buttonRect = CoachTarget.rectOf(CoachSpot.recordButton);
  final action = await Navigator.of(context, rootNavigator: true)
      .push(PageRouteBuilder<_RecordAction>(
    opaque: false,
    barrierDismissible: true,
    barrierLabel: '닫기',
    barrierColor: AppColors.menuScrim,
    transitionDuration: _menuDuration,
    reverseTransitionDuration: _menuDuration,
    pageBuilder: (_, animation, _) =>
        _RecordMenu(animation: animation, buttonRect: buttonRect),
  ));
  onClosed?.call();
  if (action == null || !context.mounted) return;
  switch (action) {
    case _RecordAction.sent:
      await startSentRecord(context, ref);
    case _RecordAction.schedule:
      await Navigator.push(context,
          MaterialPageRoute<void>(builder: (_) => const EventFormScreen()));
    case _RecordAction.received:
      // 받은 돈 적기: '어느 행사에 적을까요?' (행사가 없으면 바로 행사 만들기)
      await openReceiveMoney(context, ref);
    case _RecordAction.help:
      // 처음 볼 때와 같은 화면별 도움말 (본 적이 있어도 다시)
      await showCoach(context, helpScreen);
  }
}

const _menuDuration = Duration(milliseconds: 200);

class _RecordMenu extends ConsumerStatefulWidget {
  const _RecordMenu({required this.animation, required this.buttonRect});
  final Animation<double> animation;

  /// 기록하기 버튼 자리. X 버튼을 같은 자리에 놓는다.
  final Rect? buttonRect;

  @override
  ConsumerState<_RecordMenu> createState() => _RecordMenuState();
}

class _RecordMenuState extends ConsumerState<_RecordMenu> {
  /// 열리면 연필이 돌며 X로, 닫히기 시작하면 다시 연필로 바뀐다.
  bool _open = false;

  static const _cardWidth = 280.0;
  static const _cardHeight = 60.0;
  static const _cardGap = 10.0;
  static const _stagger = 40.0 / 200.0; // 한 장씩 40ms 차이

  static const _cards = [
    (
      _RecordAction.sent,
      CoachSpot.menuSent,
      Icons.card_giftcard,
      '보냈어요',
      '축의금·부의금을 냈어요',
      AppColors.menuSent,
      AppColors.menuSentSoft,
    ),
    (
      _RecordAction.schedule,
      CoachSpot.menuSchedule,
      Icons.event_outlined,
      '일정 추가',
      '청첩장·부고를 받았어요',
      AppColors.menuSchedule,
      AppColors.menuScheduleSoft,
    ),
    (
      _RecordAction.received,
      CoachSpot.menuReceive,
      Icons.playlist_add,
      '행사 장부 작성',
      '결혼식 · 돌잔치 손님 명단을 적어요',
      AppColors.menuReceive,
      AppColors.menuReceiveSoft,
    ),
    (
      _RecordAction.help,
      CoachSpot.menuHelp,
      Icons.question_mark_rounded,
      '도움말',
      '이 화면 사용법을 봐요',
      AppColors.menuHelp,
      AppColors.menuHelpSoft,
    ),
  ];

  @override
  void initState() {
    super.initState();
    widget.animation.addStatusListener(_onAnimationStatus);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _open = true);
      showCoachOnce(context, ref.read(prefsProvider), CoachScreen.recordMenu);
    });
  }

  void _onAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.reverse && mounted) {
      setState(() => _open = false);
    }
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_onAnimationStatus);
    super.dispose();
  }

  /// 버튼에 가까운 아래 카드부터 차례로 올라온다. 닫을 때는 그 반대.
  Widget _appear(int index, Widget child) {
    final fromBottom = _cards.length - 1 - index;
    final start = (fromBottom * _stagger).clamp(0.0, 0.6);
    final progress = CurvedAnimation(
      parent: widget.animation,
      curve: Interval(start, (start + 0.4).clamp(0.0, 1.0), curve: Curves.easeOut),
    );
    return AnimatedBuilder(
      animation: progress,
      child: child,
      builder: (_, child) => Opacity(
        opacity: progress.value,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - progress.value)),
          child: child,
        ),
      ),
    );
  }

  Widget _card(
      (_RecordAction, CoachSpot, IconData, String, String, Color, Color) c) {
    final (action, spot, icon, title, sub, color, soft) = c;
    final testId = switch (action) {
      _RecordAction.sent => 'menu_sent',
      _RecordAction.schedule => 'menu_schedule',
      _RecordAction.received => 'menu_received',
      _RecordAction.help => 'menu_help',
    };
    return TestId(testId, child: CoachTarget(
      spot: spot,
      // 글자를 크게 키운 폰에서는 카드가 아래로 늘어나 글자가 잘리지 않게 한다
      child: Container(
        width: _cardWidth,
        constraints: const BoxConstraints(minHeight: _cardHeight),
        child: Material(
          color: AppColors.background,
          elevation: 2,
          shadowColor: AppColors.menuScrim,
          borderRadius: BorderRadius.circular(30),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).pop(action),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 6, 10, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: AppText.menuTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        Text(sub,
                            style: AppText.sub,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: soft, borderRadius: BorderRadius.circular(12)),
                    child: Icon(icon, size: 22, color: color),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // 기록하기 버튼의 오른쪽 아래를 기준으로 같은 자리에 놓는다.
    final rect = widget.buttonRect;
    final right =
        rect == null ? AppSpacing.page : media.size.width - rect.right;
    final bottom = rect == null
        ? media.padding.bottom + 96
        : media.size.height - rect.bottom;
    return Stack(
      children: [
        Positioned(
          right: right,
          bottom: bottom + RecordFab.size + 14,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < _cards.length; i++) ...[
                if (i > 0) const SizedBox(height: _cardGap),
                _appear(i, _card(_cards[i])),
              ],
            ],
          ),
        ),
        Positioned(
          right: right,
          bottom: bottom,
          child: CoachTarget(
            spot: CoachSpot.menuClose,
            child: TestId('menu_close', child: RecordFab(
              icon: _open ? Icons.close : Icons.edit_outlined,
              tooltip: _open ? '닫기' : '기록하기',
              onPressed: () => Navigator.of(context).pop(),
            )),
          ),
        ),
      ],
    );
  }
}
