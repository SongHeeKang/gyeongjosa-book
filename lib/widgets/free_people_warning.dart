import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/limit_service.dart';
import '../services/limits.dart';
import '../theme/app_theme.dart';
import 'pro_gate.dart';
import 'test_id.dart';

/// 남은 무료 인원 안내 문구 (0명이면 다 찼다는 안내)
String freePeopleWarningText(int remaining) => remaining > 0
    ? '무료로 $remaining명 더 적을 수 있어요'
    : '무료 ${FreeLimits.people}명이 다 찼어요. 이미 등록한 사람은 계속 적을 수 있어요';

/// 무료 인원이 [kFreePeopleWarnRemaining]명 이하로 남았을 때 입력 화면 위에 보이는 연한 주황 한 줄 (추가 AG).
/// 팝업이 아니라 입력 흐름을 끊지 않는다. 오른쪽 [프로 보기]는 결제 화면을 띄우고,
/// 닫으면 적던 내용은 그대로 남는다. 프로는 보이지 않는다.
/// 새 사람이 생길 수 있는 화면(내 행사 장부 작성 · 보냈어요 · 일정 추가 · 사람 추가)에만 둔다.
/// 다른 사람 행사를 적는 화면에는 두지 않는다.
class FreePeopleWarning extends ConsumerWidget {
  const FreePeopleWarning({super.key, this.padding = EdgeInsets.zero});
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final remaining = ref.watch(remainingPeopleProvider).value;
    if (remaining == null || remaining > kFreePeopleWarnRemaining) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: padding,
      child: TestId(
        'free_remaining',
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.freeWarnSoft,
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.only(left: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  freePeopleWarningText(remaining),
                  style: AppText.sub.copyWith(
                      color: AppColors.freeWarn, fontWeight: FontWeight.w500),
                ),
              ),
              TestId(
                'btn_free_pro',
                child: TextButton(
                  style: TextButton.styleFrom(
                      minimumSize: const Size(48, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 12)),
                  onPressed: () => showPaywall(context, ref),
                  child: const Text('프로 보기', style: AppText.link),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
