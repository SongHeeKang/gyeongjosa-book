import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'test_id.dart';

/// 홈 달력에서 갈 수 있는 연도 (기획서 3-1, 12-01)
const kCalendarMinYear = 1950;
const kCalendarMaxYear = 2100;

/// 아래에서 올라오는 '어느 달로 갈까요?' (오른쪽 위 X, 바깥 누르기 · 뒤로 가기로도 닫힘).
/// 연도는 숫자 직접 입력 또는 ‹ ›(1년씩), 월은 1~12월 버튼. [이동]을 누르면 그달(1일)을 돌려준다.
Future<DateTime?> showMonthJumpSheet(BuildContext context, DateTime shown) =>
    showModalBottomSheet<DateTime>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => MonthJumpSheet(initial: shown),
    );

class MonthJumpSheet extends StatefulWidget {
  const MonthJumpSheet({super.key, required this.initial});
  final DateTime initial;

  @override
  State<MonthJumpSheet> createState() => _MonthJumpSheetState();
}

class _MonthJumpSheetState extends State<MonthJumpSheet> {
  late final _year = TextEditingController(text: '${widget.initial.year}');
  late int _month = widget.initial.month;

  @override
  void dispose() {
    _year.dispose();
    super.dispose();
  }

  /// 칸의 연도. 비었거나 1950~2100 밖이면 null
  int? get _validYear {
    final y = int.tryParse(_year.text);
    if (y == null || y < kCalendarMinYear || y > kCalendarMaxYear) return null;
    return y;
  }

  /// ‹ › : 칸의 연도(못 읽으면 처음 연도)에서 1년씩, 범위 안으로
  void _step(int delta) {
    final base = int.tryParse(_year.text) ?? widget.initial.year;
    final next = (base + delta).clamp(kCalendarMinYear, kCalendarMaxYear);
    setState(() {
      _year.text = '$next';
      _year.selection = TextSelection.collapsed(offset: _year.text.length);
    });
  }

  Widget _arrow(String id, String tooltip, IconData icon, int delta) => TestId(
        id,
        child: IconButton(
          tooltip: tooltip,
          constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
          onPressed: () => _step(delta),
          icon: Icon(icon, size: 28, color: AppColors.icon),
        ),
      );

  Widget _monthButton(int m) {
    final on = m == _month;
    final style = on
        ? FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.background,
            minimumSize: const Size.fromHeight(52),
            padding: EdgeInsets.zero,
            textStyle: AppText.listName.copyWith(fontWeight: FontWeight.w700),
          )
        : OutlinedButton.styleFrom(
            foregroundColor: AppColors.text,
            side: const BorderSide(color: AppColors.divider),
            minimumSize: const Size.fromHeight(52),
            padding: EdgeInsets.zero,
            textStyle: AppText.listName,
          );
    void pick() => setState(() => _month = m);
    final label = Text('$m월', maxLines: 1);
    return TestId(
      'month_jump_m$m',
      selected: on,
      child: on
          ? FilledButton(style: style, onPressed: pick, child: label)
          : OutlinedButton(style: style, onPressed: pick, child: label),
    );
  }

  @override
  Widget build(BuildContext context) {
    final year = _validYear;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.page, 12, 12, 8),
                child: Row(
                  children: [
                    const Expanded(
                        child: Text('어느 달로 갈까요?', style: AppText.appTitle)),
                    TestId('month_jump_close', child: IconButton(
                      tooltip: '닫기',
                      constraints:
                          const BoxConstraints(minWidth: 48, minHeight: 48),
                      onPressed: () => Navigator.pop(context),
                      icon: Container(
                        width: 32,
                        height: 32,
                        decoration: const BoxDecoration(
                            color: AppColors.closeCircle, shape: BoxShape.circle),
                        child: const Icon(Icons.close,
                            size: 20, color: AppColors.icon),
                      ),
                    )),
                  ],
                ),
              ),
              // 연도: ‹ [2026] ›
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page - 8),
                child: Row(
                  children: [
                    _arrow('month_jump_prev_year', '이전 해', Icons.chevron_left, -1),
                    Expanded(
                      child: TestId('month_jump_year', child: TextField(
                        controller: _year,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(4),
                        ],
                        textAlign: TextAlign.center,
                        style: AppText.appTitle,
                        decoration: InputDecoration(
                          suffixText: '년',
                          suffixStyle: AppText.appTitle,
                          border: const OutlineInputBorder(),
                          enabledBorder: OutlineInputBorder(
                              borderSide: BorderSide(
                                  color: year == null
                                      ? AppColors.error
                                      : AppColors.divider)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 12),
                        ),
                        onChanged: (_) => setState(() {}),
                      )),
                    ),
                    _arrow('month_jump_next_year', '다음 해', Icons.chevron_right, 1),
                  ],
                ),
              ),
              if (year == null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.page, 6, AppSpacing.page, 0),
                  child: TestId('month_jump_error', child: Text(
                      '$kCalendarMinYear~$kCalendarMaxYear 사이로 적어 주세요',
                      textAlign: TextAlign.center,
                      style: AppText.sub.copyWith(color: AppColors.error))),
                ),
              const SizedBox(height: 16),
              // 월: 3줄 × 4칸
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
                child: Column(
                  children: [
                    for (var r = 0; r < 3; r++) ...[
                      if (r > 0) const SizedBox(height: 8),
                      Row(
                        children: [
                          for (var c = 0; c < 4; c++) ...[
                            if (c > 0) const SizedBox(width: 8),
                            Expanded(child: _monthButton(r * 4 + c + 1)),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.page, 20, AppSpacing.page, 16),
                child: TestId('btn_month_jump', child: FilledButton(
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(56)),
                  onPressed: year == null
                      ? null
                      : () => Navigator.pop(context, DateTime(year, _month)),
                  child: Text(year == null ? '이동' : '$year년 $_month월로 이동'),
                )),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
