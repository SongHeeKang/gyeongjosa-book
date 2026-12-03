# 경조사 장부 — 프로젝트 규칙

- 나는 개발 비전공자야. 작업이 끝나면 무엇을 바꿨는지, 내가 폰에서 무엇을 확인하면 되는지 한국어로 짧게 설명해줘.
- Android 전용 앱. 모든 화면 문구는 한국어.
- 서버 없음. 데이터는 sqflite로 기기에만 저장.
- 상태 관리는 flutter_riverpod.
- 폴더 구조: lib/models, lib/data, lib/screens, lib/widgets, lib/services.
- 금액은 정수(원) 저장, 화면에는 50,000원 형식으로 표시.
- 글자 크기는 넉넉하게, 버튼은 크게 (40~60대 사용자 고려).
- 변경할 때마다 flutter analyze를 돌려 경고 없이 마무리.
- 각 단계가 끝나면 flutter analyze 통과 확인 후, 한국어 커밋 메시지로 커밋하고 push한다.

## 참고 (구현 메모)

- 기획서(`docs/v1 최종 기획서*.md`)는 2026-12-02 출시 준비로 모두 지웠다(맥 휴지통). 새 기획서를 받으면 같은 자리에 두고, 공개 저장소이므로 커밋하지 않는다(.gitignore). Claude Docs 링크는 VS Code에서 읽을 수 없으니 이 파일을 본다. 개인정보처리방침은 노션(`kPrivacyPolicyUrl`)이라 저장소의 PRIVACY.md는 지웠다. Play 등록 · 결제 테스트 안내는 `docs/PLAY_STORE_등록안내.md` 하나.
- 앱 이름: 경조사 장부 / 패키지: com.appmihk.gyeongjosa (2026-12-03 com.heekangsong에서 바꿈, Play 등록 전)
- DB 스키마 변경 시 `lib/data/database_helper.dart`의 `_dbVersion`을 올리고 `_migrations`에 단계를 추가한다. 기존 데이터를 지우는 마이그레이션은 금지.
- 무료 한도: 사람 50명(`kFreePeopleLimit`, 이 상수 하나만 바꾸면 문구까지 바뀜), 내 행사 1개. 관계별·연도별 차트만 프로 전용 (`lib/services/limits.dart`). 공유 · 다운로드(엑셀 .xlsx · 텍스트)는 무료: 홈(주고받은 내역) · 행사 상세(그 행사) 오른쪽 위 [공유] [다운로드] 아이콘(사람 탭 · 행사 탭에는 없음. 행사 탭의 행사 장부 전체 공유 · 다운로드와 그 코드는 2026-11-27 v1에서 없앰). 기록이 없으면 회색. 받기 끝내기 화면의 [공유하기]도 같은 선택창. 만드는 코드는 `lib/services/export_service.dart` 한 곳(행사 텍스트는 `ledger_text_format.dart` 재사용), 아이콘 · 선택창은 `lib/widgets/share_download.dart`. 다운로드는 `FilePicker.saveFile`(권한 요청 없음). 보관/지우기 질문은 다른 사람 행사 상세에서 공유한 뒤에만. 숨긴 [정보] 시트에 파일 종류 · 형식 버전(1)을 넣는다. 설정의 CSV 내보내기는 없앴다.
- 행사는 만들 때 '누구 행사예요?'를 한 번 고른다(`reception_form_screen.dart`). 행사 탭 묶음 제목의 [+ 추가]는 그 종류로 골라 둔 채 연다(`openCreateEventOf`, 내 행사는 누르는 순간 한도 검사). 행사 0개 · 홈 일정 없음은 같은 `EmptyView`. 내 행사는 events + people/records('받음'), 다른 사람 행사는 receptions + reception_entries에만 저장하고 사람 탭 · 통계 · 한도에 넣지 않는다. 다른 사람 행사를 적는 중에는 결제 화면을 띄우지 않는다. 내 행사 한도는 [내 행사]를 고르는 순간 · [내 행사로 바꾸기]를 누르는 순간 검사한다.
- 장부 보내기는 글자만(파일 없음, 무료). 보내는 글 형식은 `lib/services/ledger_text_format.dart` 한 곳(`LedgerText.build`, 테스트는 `test/ledger_text_test.dart`). 100명(`kShareChunkSize`)씩 나눠 보낸다. share_plus에 subject를 넣지 않는다.
- 받은 장부 가져오기(붙여넣기 · 예전 JSON)는 v1에서 없앴다. 입구는 추가 X, 가져오기 화면 두 개(`ledger_import_screen.dart`, `reception_import_screen.dart`)는 추가 Y에서 지웠다. 2026-11-27 정리: 텍스트 읽기(`LedgerText.parse` · `ParsedLedger`), 예전 JSON 장부 파일 읽기 · 만들기(`reception_file_service.dart`, `ReceptionPackage.parse` · `toJsonString`)는 지웠다. 저장소의 `planImport` · `applyImport`는 [내 행사로 바꾸기]가 쓰므로 남아 있다.
- 엑셀 장부 가져오기(기획서 4-1, 추가 AH): v1에서는 숨김 — `kShowExcelImport = false`(`app_config.dart`), 테스트 메뉴 '엑셀 가져오기 보이기'(`showExcelImportProvider`, `PrefKeys.devExcelImport`)로만 켠다. 출시 후 v1.1에서 상수만 true. 읽기는 `lib/services/excel_import_service.dart`(시트 · 열 이름은 `ExportService`의 상수를 같이 씀), 화면은 `lib/screens/excel_import_screen.dart`(안내 → 미리보기 → 같은 이름 확인 → 완료), 저장은 `Repository.importLedger`(한 트랜잭션, 무료면 `maxPeople` · `maxMyEvents`로 다시 세어 `PeopleLimitReached` / `MyEventLimitReached`). DB v9: `events.import_key` · `import_at`(같은 장부 두 번 방지), `people.needs_review`(같은 이름을 '다른 사람'으로 가져옴 → 사람 탭 '확인 필요', 사람 상세 [확인했어요]). 일부만 가져오기는 없다.
- 결제 화면 프로 혜택은 4줄(사람 무제한 · 내 행사 여러 개 · 관계별 · 연도별 상세 통계 · 한 번 결제로 평생, 숫자는 `FreeLimits` 상수). 엑셀 · 공유는 무료라 넣지 않는다. 행사 텍스트 끝 줄은 '경조사 장부 앱으로 정리했어요' + Play 스토어 링크.
- (가져오기를 다시 켤 때 규칙, 코드는 git 기록에서 되살림) 붙여넣어 가져오기만 사람 한도를 적용한다(넘으면 "N명 중 n명까지" 결제 화면, 같은 메시지로 나중에 마저). 같은 줄(행사 이름 · 날짜 · 이름 · 금액 · 구분)은 두 번 저장하지 않는다. 예전 JSON 장부 파일은 [예전 장부 파일 가져오기]로 읽기만 한다. 파일 연결(intent-filter)은 없앴다.
- 남은 무료 인원 안내(추가 AG): `kFreePeopleWarnRemaining`(=10, `limits.dart`) 이하면 `FreePeopleWarning`(`lib/widgets/free_people_warning.dart`, 연한 주황 한 줄 + [프로 보기] → 결제 화면) — 내 행사 장부 작성 · 빠른 연속 입력 · 보냈어요(사람 고르기) · 일정 추가 · 사람 추가 위. 다른 사람 행사 화면에는 두지 않는다. 사람 탭은 막대가 주황(`AppColors.freeWarn`) + 막대 아래 같은 줄(전체 인원 기준, 칩 · 검색과 상관없이 막대 보임). 행사 만들기에서 무료 사용자가 [내 행사]를 고르면 '무료는 사람 50명까지…평생 {가격}으로…' 파랑 상자(가격은 `purchaseProvider.priceText`, 수정 화면 · 프로는 안 보임).
- 이미 입력한 기록의 보기·수정·삭제는 한도와 상관없이 항상 허용.
- **2026-11-26: `testBuild = false`로 바꿨다.** 릴리스 APK · AAB에는 테스트 메뉴가 없고, flutter run · debug APK에서만 보인다. '더미데이터 추가' 코드는 사용자 요청으로 아직 남겨 뒀다(릴리스에서는 메뉴가 없어 못 씀). Play 등록 안내는 `docs/PLAY_STORE_등록안내.md`, 스토어 아이콘은 `store/icon_512.png`. 업로드 서명 키 · AAB · 문의 이메일(appmihk87@gmail.com 사용 예정)은 사용자가 따로 요청할 때 진행.
- **업로드 서명 키(2026-12-02):** `~/Setup/keys/gyeongjosa/upload-keystore.jks`(별칭 `upload`, SHA-256 ED:EB:90:06…), 설정은 `android/key.properties`(git 제외). release 빌드(AAB · 폰용 APK)는 이 키로 서명되고, key.properties가 없으면 release는 테스트 키로, AAB는 만들지 않는다(build.gradle.kts). 스토어 이미지는 `store/feature_graphic.png` · `store/screenshots/`(예시 이름 데이터).
- **Google Play 업로드 전 필수:** 설정의 테스트 도구(isPro 켜기/끄기 등)를 없앤다. `lib/services/app_config.dart`의 `testBuild`를 `false`로 바꾸면 APK·AAB에서 사라진다. 사용자가 출시·AAB·Play Console 업로드를 언급하면 먼저 이 작업을 하자고 요청할 것. `testBuild`가 `true`이면 `flutter build appbundle`은 일부러 실패한다. 이때 테스트 메뉴의 '더미데이터 추가'(`lib/data/dummy_data.dart`, 저장소의 더미 함수)도 사용자에게 알리고 코드째 지운다.
- Google 드라이브 백업은 v1에서 뺐다(추가 W). Drive API · google_sign_in · OAuth 설정을 쓰지 않는다. 백업은 ① 다운로드 자동 백업(최근 7개) ② 안드로이드 자동 백업(allowBackup, backup_rules · data_extraction_rules에 DB · 설정 포함) ③ 백업 파일 → 공유창.
- 내 행사 한도: 버튼을 누르는 순간 `LimitService.canCreateMyEvent`, 저장 순간 `LimitService.saveMyEvent` + 저장소의 `maxMyEvents`(트랜잭션 안에서 다시 세어 넘으면 `MyEventLimitReached`). 내 행사를 만드는 새 입구를 만들면 둘 다 거치게 하고, 저장 버튼은 첫 await 전에 막는다(빠른 연속 누르기).
- 홈 요약 카드(추가 AE): 제목 '2026년 나의 경조사 ⌄'를 누르면 '어느 기간을 볼까요?'(`lib/widgets/period_sheet.dart`): 전체 기간 · 기록 있는 연도(최신순, 올해는 항상, `recordYearCounts`). 고른 기간은 `homePeriodProvider`(저장 안 함, 다시 켜면 올해), 합계는 `summaryFor`(→ `yearTotals` / `allTotals`) 한 곳. 바뀌는 건 요약 카드뿐. 다가오는 일정 · '일정 전체' 화면의 D-n도 줄 오른쪽 끝 › 앞(`dDayLabel`, 가장 가까운 것만 파랑).
- 홈: 기록 · 일정이 없어도 요약 카드 → '일정'(달력 + 다가오는 일정, '다가오는 일정이 없어요.') → 최근 6개월(축 · 월 라벨 · 범례만 있는 빈 그래프, 문구 없음) → 최근 기록 순서로 늘 보인다.
- 홈 '일정'(추가 AC, `lib/widgets/home_calendar.dart`): 주간 띠(기본) ↔ 월 달력(파란 글자 '월 달력' / '주간', `PrefKeys.homeCalendarMonth`에 저장). 날짜 목록의 일정 · 행사 줄 오른쪽 끝(금액 자리, › 앞) D±n(지난 날 'D+n' 회색, 오늘 'D-day', 앞으로 'D-n' 파랑)은 `dDayLabel`(format.dart) 한 곳, 다가오는 일정도 같이 씀. 보냄 · 받음 줄은 금액 오른쪽 끝 + › → 사람 상세. 점은 보냄 코랄 · 받음 파랑 · 일정/행사 회색(다른 사람 행사 손님 금액은 넣지 않음). 날짜를 누르면 그날 내역, 다시 누르면 다가오는 일정. 표시 중인 주 · 달만 `calendarDataProvider`로 읽는다. 다가오는 일정 = 일정 + 내 행사 + 다른 사람 행사(오늘 포함, `UpcomingItem`). '일정 전체 보기'는 목록 아래. 달력 제목('2026년 12월' · 주간 '12월 1주') ⌄를 누르면 '어느 달로 갈까요?'(`lib/widgets/month_jump_sheet.dart`, 연도 1950~2100 입력 · ‹ ›, 월 3×4): 월 달력은 그달, 주간은 그달 1일이 있는 주(이번 달이면 오늘 주), 고른 날짜는 풀린다.
- 화면 이름: '받은 돈 적기' → '행사 장부 작성'(연필 메뉴 · 입력 화면 제목), 내 행사 상세 [장부 작성], 다른 사람 행사 상세 [이어서 작성]. 클래스 이름(ReceiveMoneyScreen 등)은 그대로. 빈 화면 화살표는 없앴다. 세 섹션은 `CollapsibleSection`(`lib/widgets/collapsible_section.dart`)으로 접고 편다: 제목 · 화살표를 누르면 접힘, 링크('전체 보기' · '통계 ›')는 접지 않음, 접히면 '· n개' / '· n건', 상태는 prefs(`PrefKeys.homeCollapsed`)에 저장, 새 기록이 생겨도 저절로 펴지 않음. '최근 6개월' 그래프는 통계 탭과 같은 `GroupedBarChart`(`lib/widgets/grouped_bar_chart.dart`).
- 홈 백업 아이콘 · 백업 안내 선택창(`lib/widgets/backup_guide.dart`)과 첫 실행 가이드의 백업 장은 `kShowHomeBackup`(`lib/services/app_config.dart`, v1은 false)로 숨겼다. true로 바꾸면 다시 보인다. 설정의 'Google 자동 백업' 안내 줄은 v1에서 뺐다(manifest의 allowBackup · 규칙 파일은 그대로, 출시 전 재검토).
- 행사 수정(추가 AA): 내 행사 · 다른 사람 행사 상세의 [수정] → `ReceptionFormScreen.edit`(같은 화면 재사용, '누구 행사예요?'는 회색). 구분은 한 줄씩 고치고 손님이 있는 구분은 지울 수 없다. 저장은 `Repository.updateMyEventInfo` / `updateReceptionInfo`(구분 이름 바꾸면 기존 손님 · 기록도, 내 행사 날짜를 바꾸면 '받음' 기록 날짜도). 삭제는 수정 화면 맨 아래 [행사 삭제](두 번 확인, `lib/screens/event_actions.dart`). 내 행사 삭제는 행사만 지우고 받음 기록은 남긴다. 남의 행사(일정)는 ⋮ 메뉴 그대로.
- 홈 '다가오는 일정' · '최근 기록'은 개수 제한 없이 전부 넣고 `CappedScrollList`(`lib/widgets/capped_scroll_list.dart`)로 약 4.5줄까지만 보이며 안에서 스크롤, 끝에 닿으면 화면 전체로 넘긴다.
- 뒤로 가기(추가 Z): 열린 창 · 메뉴 · 도움말 → 이전 화면 → 홈이 아닌 탭이면 홈 탭 → 홈이면 '앱을 종료할까요?'([종료]만 `SystemNavigator.pop`). 탭 처리는 `MainShell`의 `PopScope`. 입력 화면 · 창(내역 · 사람 · 일정 · 행사 만들기)은 `UnsavedChangesGuard`(`lib/widgets/unsaved_guard.dart`)로 감싸 처음 값과 다르면 "작성 중인 내용이 있어요" [계속 작성] [나가기]. 새 입력 화면을 만들면 같이 감싼다. 첫 실행 가이드는 이전 장으로. manifest에 `enableOnBackInvokedCallback="true"`(예측 뒤로 가기).
- 화면별 도움말: 내용은 `lib/widgets/screen_coach.dart`의 `CoachScreen`, 모양은 `coach_mark.dart`. (12-01) 상단 (?) 아이콘은 모든 화면에서 없앴다. 다시 보기는 연필 버튼 메뉴 맨 아래 [도움말] 카드(누른 탭의 도움말, `showRecordMenu(helpScreen:)`)와 설정 > 사용 방법. '알겠어요' 위 안내는 탭 · 기록하기 메뉴면 '연필 버튼 > 도움말에서…', 상세 · 입력 화면은 '설정 > 사용 방법에서…'(`CoachScreen.fromRecordMenu`). 행사 탭이 비어 있으면 빈 화면을 가리킨다(`myEventsEmpty`). 새 자리는 `CoachTarget`으로 감싼다. 자동 표시는 화면별로 한 번이고, 접수 화면은 첫 저장 전에만 띄운다. 한 화면의 설명은 최대 3개이고, 설명이 적힌 항목이 모여 있으면 하나로 묶는다.
- 행사장 접수와 받은 명단 직접 입력의 금액칸 · 금액 버튼 · 최근 저장은 `lib/widgets/amount_pad.dart`의 공통 위젯을 쓴다. 식권 · 계좌 칩과 구분은 접수에만 있다.
- 안드로이드 설정의 '데이터 삭제' 보호 화면(추가 C, manageSpaceActivity)은 추가 AC에서 없앴다. 기본 확인창만 뜨고 지워진다.
- 자동 백업: 기록이 바뀌면(`dbVersionProvider`) 5초 뒤 Download/경조사장부/에 저장한다(`lib/services/auto_backup_service.dart`, `DownloadBackup.kt`). 빈 장부로는 백업하지 않고, 이번 앱 데이터에서 만든 파일만 덮어쓴다. Android 10 이상에서만 동작한다.
- 자동화 테스트는 이 저장소 밖의 별도 프로젝트(AutoTest: Python + behave + Appium + Allure)에 있다. 주요 위젯은 `lib/widgets/test_id.dart`의 `TestId('이름', child: ...)`로 감싸 resource-id를 붙인다. 화면을 고칠 때 이 식별자를 지우거나 이름을 바꾸지 않는다(바꾸면 README 표와 시나리오도 함께 고친다). 자동화용 APK는 debug 빌드.
- 폰용 APK: VS Code 'Tasks: Run Task > 폰용 APK 올리기' = `scripts/upload_apk.sh`(release 빌드 → `경조사장부_{버전}_{빌드번호}_{날짜시간}.apk` → `.env.local`의 `APK_UPLOAD_DIR`(Synology Drive 동기화 폴더, git 제외)로 복사, 최근 5개만). 실행할 때마다 pubspec 빌드 번호 +1(성공했을 때만). 서명은 release 설정 그대로(2026-12-02부터 업로드 키, 그 전 APK는 `~/.android/debug.keystore` bfa9e6dc…라 한 번은 지우고 설치).
- 인앱 상품 ID: `pro_lifetime` (일회성 제품, 4,900원).
- 결제 코드는 `lib/services/purchase_service.dart`. Play와 이야기하는 부분은 `StoreClient`(실제는 `PlayStoreClient`, 테스트는 `storeClientProvider`를 가짜로, `test/purchase_test.dart`). 앱 시작 때 `queryPastPurchases`로 isPro를 맞추고(Play 값 우선, 조회 실패 · 연결 안 됨이면 기기 캐시), [구매 복원]은 `restorePurchases()` → purchaseStream의 restored · purchased(5초 안에 안 오면 '복원할 구매가 없어요'). pending은 프로로 켜지 않고 확인(completePurchase)도 하지 않는다.
- 설정 [문의하기] · [개인정보처리방침]은 `lib/services/support_links.dart`. 주소는 `kSupportEmail` · `kPrivacyPolicyUrl`(app_config.dart) 상수 하나씩. mailto는 `Uri.encodeComponent`로 이어 붙인다(queryParameters 금지, 공백이 '+'). 본문 끝에 앱 버전 · 기기 · 안드로이드(device_info_plus). 열기에 실패하면 주소 복사 + 스낵바. [오픈소스 라이선스]는 `showLicensePage`, 글꼴 OFL은 main.dart에서 `LicenseRegistry`에 넣는다.
- 홈 '얼마 내셨어요?' 카드는 v1에서 숨김: `kShowHowMuchCard = false`(`showHowMuchCardProvider`, 코드는 남김).
- 알림은 정확한 알람 권한 없이 일반 예약 알림(inexactAllowWhileIdle)만 사용. 일정마다 `reminder_days`(null 없음 · 0 당일 · 1 · 2)와 `reminder_hour`(0~23, DB v8). 새 일정 기본 1일 전 오전 9시. 예전 `notify` 컬럼은 읽지 않는다. 일정 화면 칩 [없음][2일 전][1일 전][당일] + 시간(1시간 단위). 권한이 꺼져 있으면 칩을 고를 때 허용 창 또는 [설정 열기] 안내(`ensureReminderPermission`), 저장은 막지 않는다. 앱을 켤 때 거절해도 스낵바 없음. 홈 '알림이 꺼져 있어요 · 켜기'는 알림 켠 다가오는 일정이 있을 때만. 설정에 켜짐/꺼짐 + [설정 열기].
- 사람 탭 인원은 헤더가 아니라 칩 아래 제목 줄('전체 n명', 무료면 '· 무료 50명까지' + 막대).

## 디자인 (A 클린 화이트 + 아이콘 1)

- 색 · 글자 · 간격은 `lib/theme/app_theme.dart`(AppColors / AppText / AppSpacing)만 사용. 화면에 색 코드를 직접 쓰지 않는다.
- 카드 박스 · 그림자 대신 1px 구분선(AppDivider)으로 섹션을 나눈다. 좌우 여백 24, 섹션 간격 28.
- 금액: 받은 돈 '+50,000원' 파랑(`AppColors.received`), 보낸 돈 '−50,000원' 코랄(`AppColors.sent`, #D85A30). 그래프 보냄 막대도 코랄. 빨강(`error`)은 오류 · 경고 전용 (`signedWon`, `AppColors.amount`).
- 글꼴은 assets/fonts의 Noto Sans KR(400/500/700). 하단 메뉴 아이콘은 assets/icons의 SVG를 SvgTheme(currentColor)로 칠한다 (colorFilter 금지).
