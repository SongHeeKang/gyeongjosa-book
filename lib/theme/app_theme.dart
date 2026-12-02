import 'package:flutter/material.dart';

/// 디자인 A (클린 화이트): 흰 바탕 + 파란 포인트 하나.
/// 모든 화면은 여기 있는 색 · 글자 · 간격만 쓴다.
class AppColors {
  static const background = Color(0xFFFFFFFF);
  static const text = Color(0xFF111827); // 기본 글자
  static const textSub = Color(0xFF4B5563); // 보조 글자
  static const textHint = Color(0xFF9CA3AF); // 연한 안내 글자 (빈 그래프 가운데 문구)
  static const icon = Color(0xFF374151); // 아이콘 버튼, 덜 급한 D-day
  static const divider = Color(0xFFE5E7EB); // 구분선
  static const primary = Color(0xFF2563EB); // 포인트 (받은 금액, D-day, 선택 탭, 버튼)
  static const link = Color(0xFF1D4ED8); // 링크 (전체 보기)
  static const primarySoft = Color(0xFFEFF4FF); // 선택된 칩 배경
  static const error = Color(0xFFDC2626);
  /// 보낸 돈 = 코랄, 받은 돈 = 포인트 파랑. 금액 글자 · 그래프 막대 색은 이 두 상수만 쓴다.
  /// (빨강 [error]은 오류 · 경고 전용)
  static const sent = Color(0xFFD85A30);
  static const received = primary;
  static const sentSoft = Color(0xFFFBE9E3); // '보냄' 칩 바탕 (연한 코랄)
  static const freeWarn = Color(0xFFD97706); // 무료 인원이 얼마 안 남았을 때 글자 · 사람 탭 막대 (주황)
  static const freeWarnSoft = Color(0xFFFEF3E2); // 그 안내 줄 바탕 (연한 주황)
  static const calendarDot = textHint; // 홈 달력: 일정 · 행사 점 (회색)
  static const backupOk = success; // 홈 백업 아이콘: 7일 이내 백업
  static const backupDue = Color(0xFFF59E0B); // 홈 백업 아이콘의 주황 점: 백업 없음 · 30일 지남
  static const guidePanel = Color(0xFFEEF4FF); // 가이드 그림의 연파랑 패널
  static const guideChip = Color(0xFFDBEAFE); // 가이드 그림의 칩 바탕
  static const guideChipText = Color(0xFF1E40AF); // 가이드 그림의 칩 글자
  static const success = Color(0xFF16A34A); // 가이드 그림의 초록 체크
  static const fabShadow = Color(0x4D2563EB); // 기록하기 버튼 그림자 (포인트색 30%)
  static const coachScrim = Color(0xD1000000); // 도움말 검은 막 (불투명도 0.82)
  static const coachSmall = Color(0xB3FFFFFF); // 도움말 맨 아래 작은 안내문
  static const coachLabel = Color(0x99000000); // 도움말 설명 뒤 배경 (불투명도 0.6)
  static const menuScrim = Color(0x4D000000); // 기록하기 메뉴 뒤 배경 (불투명도 0.3)
  static const menuSent = Color(0xFFEF4444); // 기록하기 메뉴 아이콘 타일
  static const menuSentSoft = Color(0xFFFEE2E2);
  static const menuSchedule = primary;
  static const menuScheduleSoft = guideChip;
  static const menuReceive = success;
  static const menuReceiveSoft = Color(0xFFDCFCE7);
  static const menuHelp = textSub; // 기록하기 메뉴 '도움말' 카드의 회색 ? 아이콘
  static const menuHelpSoft = closeCircle; // 그 연한 회색 바탕
  static const exportExcel = Color(0xFF15803D); // 공유 · 다운로드 선택창: 엑셀 카드 표 아이콘 (진한 초록)
  static const exportExcelSoft = menuReceiveSoft; // 그 둥근 네모 바탕 (연한 초록)
  static const exportText = link; // 텍스트 카드 말풍선 (진한 파랑)
  static const exportTextSoft = guideChip; // 그 둥근 네모 바탕 (연한 파랑)
  static const closeCircle = Color(0xFFF3F4F6); // 선택창 X 버튼의 연한 회색 동그라미

  /// 받은 돈 = 포인트색, 보낸 돈 = 기본 글자색
  static Color amount(bool isSent) => isSent ? sent : received;
}

class AppSpacing {
  static const page = 24.0; // 좌우 여백
  static const section = 28.0; // 섹션 사이
  static const item = 10.0; // 목록 항목 위아래 여백
  static const padButton = 48.0; // 접수 화면 키보드 위 금액 버튼 높이
  static const padButtonTight = 38.0; // 키보드를 뺀 공간이 아주 작은 폰의 금액 버튼 높이
  static const receptionTightBody = 320.0; // 이보다 공간이 작으면 접수 화면을 줄인다
  static const receptionTightPerScale = 450.0; // 글자 크기 1.0을 넘는 만큼 위 기준을 높인다
  static const shortScreenBody = 520.0; // 제목줄을 뺀 높이가 이보다 낮으면 접수 현황을 한 줄로
  static const narrowWidth = 360.0; // 너비 ÷ 글자 크기가 이보다 작으면 좁은 폰으로 본다
  // 받은 돈 적기: 이 높이(+글자 크기만큼)가 안 되면 화면 전체를 스크롤한다
  static const entryMinBase = 300.0;
  static const entryMinPerScale = 80.0;
  static const entryMinNarrowExtra = 60.0; // 좁은 폰은 현황이 두 줄이라 그만큼 더 필요
  static const receptionButton = 56.0; // 접수 화면 그 밖의 버튼 높이
  static const bottomNav = 76.0; // 하단 메뉴 높이
  static const recentLine = 28.0; // 접수 화면 '최근 저장' 한 줄 높이
}

class AppText {
  static const fontFamily = 'NotoSansKR';

  static const appTitle = TextStyle(
      fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.3, color: AppColors.text);
  static const summaryAmount = TextStyle(
      fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: AppColors.text);
  static const sectionTitle =
      TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.text);
  static const listName =
      TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: AppColors.text);
  static const sub =
      TextStyle(fontSize: 13, fontWeight: FontWeight.w400, color: AppColors.textSub);
  static const listAmount =
      TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.text);
  static const body =
      TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: AppColors.text);
  static const label =
      TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textSub);
  static const dDay = TextStyle(fontSize: 13, fontWeight: FontWeight.w700);
  static const link =
      TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.link);
  static const button = TextStyle(fontSize: 15, fontWeight: FontWeight.w700);

  // 접수 화면: 행사장에서 빠르게 보도록 크게
  static const receptionInput = TextStyle(
      fontSize: 26, fontWeight: FontWeight.w700, color: AppColors.text);
  static const receptionAmount = TextStyle(
      fontFamily: fontFamily, fontSize: 18, fontWeight: FontWeight.w700);
  static const receptionButton = TextStyle(
      fontFamily: fontFamily, fontSize: 17, fontWeight: FontWeight.w700);
  static const receptionChip = TextStyle(
      fontFamily: fontFamily, fontSize: 15, fontWeight: FontWeight.w700);
  static const receptionName = TextStyle(
      fontSize: 18, fontWeight: FontWeight.w500, color: AppColors.text);
  static const warning = TextStyle(
      fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.error);

  // 화면별 도움말
  // 자리를 잴 때와 그릴 때 글자 폭이 같도록 주변 스타일을 물려받지 않는다.
  static const coach = TextStyle(
      inherit: false,
      fontFamily: fontFamily,
      fontSize: 15,
      fontWeight: FontWeight.w500,
      height: 1.4,
      letterSpacing: 0,
      decoration: TextDecoration.none,
      color: AppColors.background);
  static const coachSmall = TextStyle(
      fontFamily: fontFamily, fontSize: 12, color: AppColors.coachSmall);
  static const coachClose = TextStyle(
      fontFamily: fontFamily, fontSize: 13, color: AppColors.background);

  // 기록하기 메뉴
  static const menuTitle = TextStyle(
      fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.text);

  // 첫 실행 가이드
  static const guideTitle = TextStyle(
      fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.text);
  static const guideBody = TextStyle(
      fontSize: 15, fontWeight: FontWeight.w400, color: AppColors.textSub);
  static const guideSmall = TextStyle(
      fontSize: 13, fontWeight: FontWeight.w400, color: AppColors.text);
}

/// 섹션을 나누는 1px 구분선
class AppDivider extends StatelessWidget {
  const AppDivider({super.key, this.indent = 0});
  final double indent;

  @override
  Widget build(BuildContext context) => Divider(
        height: 1,
        thickness: 1,
        color: AppColors.divider,
        indent: indent,
        endIndent: indent,
      );
}

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    brightness: Brightness.light,
  ).copyWith(
    primary: AppColors.primary,
    onPrimary: Colors.white,
    surface: AppColors.background,
    onSurface: AppColors.text,
    onSurfaceVariant: AppColors.textSub,
    outline: AppColors.divider,
    outlineVariant: AppColors.divider,
    surfaceContainerLowest: AppColors.background,
    surfaceContainerLow: AppColors.background,
    surfaceContainer: AppColors.background,
    surfaceContainerHigh: AppColors.background,
    surfaceContainerHighest: const Color(0xFFF3F4F6),
    error: AppColors.error,
  );

  final base = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: AppText.fontFamily,
    scaffoldBackgroundColor: AppColors.background,
    splashFactory: InkRipple.splashFactory,
  );

  final buttonShape =
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  const buttonSize = Size(64, 52);

  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.text,
      displayColor: AppColors.text,
      fontFamily: AppText.fontFamily,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: AppSpacing.page,
      titleTextStyle: AppText.appTitle,
      iconTheme: IconThemeData(color: AppColors.icon, size: 24),
      actionsIconTheme: IconThemeData(color: AppColors.icon, size: 24),
    ),
    dividerTheme: const DividerThemeData(
        color: AppColors.divider, thickness: 1, space: 1),
    cardTheme: const CardThemeData(
      elevation: 0,
      color: AppColors.background,
      margin: EdgeInsets.zero,
    ),
    iconTheme: const IconThemeData(color: AppColors.icon),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: AppColors.icon,
        minimumSize: const Size(44, 44),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.divider,
        minimumSize: buttonSize,
        shape: buttonShape,
        textStyle: AppText.button,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.text,
        minimumSize: buttonSize,
        shape: buttonShape,
        side: const BorderSide(color: AppColors.divider),
        textStyle: AppText.button.copyWith(fontWeight: FontWeight.w500),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.link,
        minimumSize: const Size(44, 44),
        textStyle: AppText.button.copyWith(fontWeight: FontWeight.w500),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      elevation: 2,
      highlightElevation: 2,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: false,
      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      labelStyle: TextStyle(fontSize: 15, color: AppColors.textSub),
      floatingLabelStyle: TextStyle(fontSize: 13, color: AppColors.primary),
      hintStyle: TextStyle(fontSize: 15, color: Color(0xFF9CA3AF)),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: AppColors.divider),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: AppColors.divider),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: AppColors.primary, width: 1.5),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: AppColors.background,
      selectedColor: AppColors.primarySoft,
      side: const BorderSide(color: AppColors.divider),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      labelStyle: const TextStyle(
          fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.text),
      secondaryLabelStyle: const TextStyle(
          fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.primary),
      checkmarkColor: AppColors.primary,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textSub,
        selectedBackgroundColor: AppColors.primarySoft,
        selectedForegroundColor: AppColors.primary,
        side: const BorderSide(color: AppColors.divider),
        minimumSize: const Size(0, 48),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.divider),
    ),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: AppSpacing.page),
      minVerticalPadding: AppSpacing.item,
      titleTextStyle: AppText.listName,
      subtitleTextStyle: AppText.sub,
      iconColor: AppColors.icon,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: AppColors.divider,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titleTextStyle: const TextStyle(
          fontFamily: AppText.fontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.text),
      contentTextStyle: const TextStyle(
          fontFamily: AppText.fontFamily,
          fontSize: 15,
          height: 1.5,
          color: AppColors.textSub),
    ),
    popupMenuTheme: const PopupMenuThemeData(
      color: AppColors.background,
      surfaceTintColor: Colors.transparent,
      textStyle: TextStyle(
          fontFamily: AppText.fontFamily, fontSize: 15, color: AppColors.text),
    ),
    datePickerTheme: const DatePickerThemeData(
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      headerBackgroundColor: AppColors.background,
      headerForegroundColor: AppColors.text,
    ),
    progressIndicatorTheme:
        const ProgressIndicatorThemeData(color: AppColors.primary),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.text,
      contentTextStyle: TextStyle(
          fontFamily: AppText.fontFamily, fontSize: 14, color: Colors.white),
    ),
    expansionTileTheme: const ExpansionTileThemeData(
      tilePadding: EdgeInsets.symmetric(horizontal: AppSpacing.page),
      shape: Border(),
      collapsedShape: Border(),
      iconColor: AppColors.icon,
      collapsedIconColor: AppColors.icon,
    ),
  );
}
