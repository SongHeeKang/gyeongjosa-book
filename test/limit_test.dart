// 추가 M · P · Q · R: 무료 한도(사람 50명 · 내 행사 1개)를 받은 돈 적기(내 행사)와
// 내 행사가 생기는 모든 입구에 똑같이 적용한다. 다른 사람 행사는 한도와 상관없다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gyeongjosa/data/database_helper.dart';
import 'package:gyeongjosa/data/providers.dart';
import 'package:gyeongjosa/data/repository.dart';
import 'package:gyeongjosa/models/event.dart';
import 'package:gyeongjosa/models/gift_record.dart';
import 'package:gyeongjosa/models/person.dart';
import 'package:gyeongjosa/models/reception.dart';
import 'package:gyeongjosa/screens/event_detail_screen.dart';
import 'package:gyeongjosa/services/excel_import_service.dart';
import 'package:gyeongjosa/screens/excel_import_screen.dart';
import 'package:gyeongjosa/screens/my_events_screen.dart';
import 'package:gyeongjosa/screens/paywall_screen.dart';
import 'package:gyeongjosa/screens/pick_event_screen.dart';
import 'package:gyeongjosa/screens/receive_money_screen.dart';
import 'package:gyeongjosa/screens/reception_form_screen.dart';
import 'package:gyeongjosa/services/limit_service.dart';
import 'package:gyeongjosa/services/limits.dart';
import 'package:gyeongjosa/services/pro_service.dart';
import 'package:gyeongjosa/services/receive_targets.dart';
import 'package:gyeongjosa/services/reception_import.dart';
import 'package:gyeongjosa/services/settings_service.dart';
import 'package:gyeongjosa/theme/app_theme.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

Event _myEvent({bool settings = true, bool meals = false}) => Event(
      id: 1,
      type: '결혼',
      title: '내 결혼식',
      date: DateTime(2026, 11, 1),
      isMine: true,
      receiveSides: settings ? const ['신랑측', '신부측'] : null,
      mealTicketEnabled: meals,
      defaultMealTickets: 1,
      methodEnabled: meals,
    );

class _FakeRepository extends Repository {
  _FakeRepository(int count, {this.event, this.myEventCount = 0})
      : super(DatabaseHelper.forTest('unused.db')) {
    for (var i = 1; i <= count; i++) {
      people.add(Person(id: i, name: '기존$i', createdAt: DateTime(2026)));
    }
  }
  final people = <Person>[];
  final records = <GiftRecord>[];
  Event? event;
  int myEventCount;

  @override
  Future<List<Person>> allPeople() async => people;
  @override
  Future<List<Person>> findPeopleByExactName(String name) async =>
      people.where((p) => p.name == name).toList();
  @override
  Future<int> countPeople() async => people.length;
  @override
  Future<int> insertPerson(Person person) async {
    final id = people.length + 1;
    people.add(Person(id: id, name: person.name, createdAt: person.createdAt));
    return id;
  }

  @override
  Future<Person?> getPerson(int id) async => people[id - 1];
  @override
  Future<int> insertRecord(GiftRecord record) async {
    records.add(record);
    return records.length;
  }

  @override
  Future<Event?> getEvent(int id) async => event;
  @override
  Future<List<GiftRecord>> recordsForEvent(int eventId) async => [
        for (final (i, r) in records.indexed.toList().reversed)
          GiftRecord(
            id: i + 1,
            personId: r.personId,
            eventId: r.eventId,
            direction: r.direction,
            amount: r.amount,
            date: r.date,
            side: r.side,
            mealTickets: r.mealTickets,
            personName: people[r.personId - 1].name,
          ),
      ];
  @override
  Future<int> countMyEvents() async => myEventCount;

  @override
  Future<Map<String, List<PersonSummary>>> peopleNamed(Set<String> names) async =>
      const {};

  /// 저장 순간 안전장치를 흉내 낸다: 한도가 있으면 넘을 때 [MyEventLimitReached]
  final insertedEvents = <Event>[];
  @override
  Future<int> insertEvent(Event event, {int? maxMyEvents}) async {
    if (event.isMine && maxMyEvents != null && myEventCount >= maxMyEvents) {
      throw const MyEventLimitReached();
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
    insertedEvents.add(event);
    if (event.isMine) myEventCount++;
    return 10 + insertedEvents.length;
  }
  @override
  Future<List<Event>> myEvents() async => [?event];
  @override
  Future<List<EventSummary>> eventSummaries() async =>
      [if (event case final e?) EventSummary(event: e, count: 0, total: 0)];
  List<ReceptionSummary> receptions = [];

  /// 다른 사람 행사 장부 작성 화면용 (추가 AG 테스트)
  @override
  Future<ReceptionPackage?> getReceptionPackage(String id) async => ReceptionPackage(
        Reception(
          id: id,
          title: '누나 결혼식',
          eventType: '결혼',
          date: DateTime(2026, 12, 26),
          sides: const ['신랑측', '신부측'],
          operatorName: '희강',
          startedAt: DateTime(2026, 12, 26, 11),
        ),
        const [],
      );
  @override
  Future<List<ReceptionSummary>> receptionSummaries() async => receptions;
  @override
  Future<ImportPlan> planImport(ReceptionPackage package,
          {int? eventId, int? maxPeople}) async =>
      const ImportPlan([], 0, 0);
}

void main() {
  setUpAll(() => initializeDateFormatting('ko_KR'));

  Future<_FakeRepository> open(WidgetTester tester, Widget home,
      {int people = 48,
      bool pro = false,
      Event? event,
      int myEvents = 0,
      Map<String, Object> extraPrefs = const {}}) async {
    tester.view.physicalSize = const Size(411 * 2, 914 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'flutter.${PrefKeys.restorePromptDone}': true,
      'flutter.${PrefKeys.devProOverride}': pro,
      'flutter.coach_seen_receiveMoney': true,
      'flutter.coach_seen_eventDetail': true,
      for (final e in extraPrefs.entries) 'flutter.${e.key}': e.value,
    });
    final prefs = await SharedPreferences.getInstance();
    final repo = _FakeRepository(people,
        event: event ?? _myEvent(), myEventCount: myEvents);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        repositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp(theme: buildAppTheme(), home: home),
    ));
    await tester.pumpAndSettle();
    return repo;
  }

  Future<void> save(WidgetTester tester, String name, String amount) async {
    await tester.enterText(find.byType(TextField).first, name);
    await tester.tap(find.text(amount));
    await tester.pumpAndSettle();
  }

  const myReceive = ReceiveMoneyScreen(target: MyEventTarget(1));

  group('받은 돈 적기 > 내 행사: 사람 50명 한도', () {
    testWidgets('사람 48명이면 49 · 50번째는 저장되고 51번째에서 결제 화면', (tester) async {
      expect(FreeLimits.people, 50);
      final repo = await open(tester, myReceive);
      expect(find.text('무료로 2명 더 적을 수 있어요'), findsOneWidget);
      expect(find.text('내 행사 · 내 결혼식'), findsOneWidget);

      await save(tester, '새손님1', '5만');
      await save(tester, '새손님2', '5만');
      expect(repo.people.length, 50);
      expect(find.byType(PaywallScreen), findsNothing);

      await save(tester, '새손님3', '10만');
      expect(find.byType(PaywallScreen), findsOneWidget);
      expect(find.text('무료 버전은 50명까지 등록할 수 있어요.'), findsOneWidget);
      expect(repo.people.length, 50);
      expect(repo.records.length, 2);

      // 결제 화면을 닫으면 적은 이름과 금액이 그대로 남아 있다
      await tester.tap(find.text('나중에 할게요'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallScreen), findsNothing);
      expect(find.text('새손님3'), findsOneWidget);
      expect(find.text('100,000'), findsOneWidget);
      expect(find.text('무료 50명이 다 찼어요. 이미 등록한 사람은 계속 적을 수 있어요'),
          findsOneWidget);
    });

    testWidgets('저장은 people + records(받음)에, 구분도 함께', (tester) async {
      final repo = await open(tester, myReceive, people: 0);
      await tester.tap(find.text('신부측'));
      await tester.pumpAndSettle();
      await save(tester, '김철수', '5만');
      final r = repo.records.single;
      expect(r.direction, '받음');
      expect(r.eventId, 1);
      expect(r.side, '신부측');
      expect(r.mealTickets, isNull);
      expect(repo.people.single.name, '김철수');
    });

    testWidgets('한도가 차도 이미 등록된 이름은 저장된다 (한도에 세지 않음)', (tester) async {
      final repo = await open(tester, myReceive, people: 50);
      await save(tester, '기존7', '5만');
      expect(find.byType(PaywallScreen), findsNothing);
      expect(repo.people.length, 50);
      expect(repo.records.single.personId, 7);
    });

    testWidgets('프로는 51번째도 결제 화면 없이 저장되고 남은 인원 안내가 없다', (tester) async {
      final repo = await open(tester, myReceive, people: 50, pro: true);
      expect(find.textContaining('무료로'), findsNothing);
      await save(tester, '새손님', '5만');
      expect(find.byType(PaywallScreen), findsNothing);
      expect(repo.people.length, 51);
    });

    testWidgets('추가 AG: 남은 인원 11명(39명)이면 안내 없음, 10명(40명)부터 주황 안내 + [프로 보기]', (tester) async {
      await open(tester, myReceive, people: 39);
      expect(find.textContaining('무료로'), findsNothing);
    });

    testWidgets('추가 AG: 40명이면 "무료로 10명 더", [프로 보기] → 결제 화면 → 닫으면 적던 이름 · 금액 그대로',
        (tester) async {
      await open(tester, myReceive, people: 40);
      expect(find.text('무료로 10명 더 적을 수 있어요'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '새손님');
      await tester.pumpAndSettle();
      await tester.tap(find.text('프로 보기'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallScreen), findsOneWidget);
      await tester.tap(find.text('나중에 할게요'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallScreen), findsNothing);
      expect(find.text('새손님'), findsOneWidget);
    });

    testWidgets('추가 AG: 49명이면 "무료로 1명 더"', (tester) async {
      await open(tester, myReceive, people: 49);
      expect(find.text('무료로 1명 더 적을 수 있어요'), findsOneWidget);
    });

    testWidgets('추가 AG: 다른 사람 행사 장부 작성 화면에는 안내가 없다', (tester) async {
      await open(tester, const ReceiveMoneyScreen(target: ReceptionTarget('r1')),
          people: 45);
      expect(find.textContaining('무료로'), findsNothing);
      expect(find.text('프로 보기'), findsNothing);
    });
  });

  group('내 행사 상세 [받은 돈 적기]', () {
    testWidgets('설정한 행사는 질문 없이 바로 입력 화면, 식권 · 계좌 칩이 설정대로 보인다',
        (tester) async {
      await open(tester, const EventDetailScreen(eventId: 1),
          event: _myEvent(meals: true), myEvents: 1);
      expect(find.text('장부 작성'), findsOneWidget);
      expect(find.textContaining('가져오기'), findsNothing);
      expect(find.text('장부 보내기'), findsNothing);
      expect(find.byTooltip('공유하기'), findsOneWidget);
      expect(find.byTooltip('폰에 저장'), findsOneWidget);
      expect(find.text('행사장 접수'), findsNothing);
      await tester.tap(find.text('장부 작성'));
      await tester.pumpAndSettle();
      expect(find.byType(ReceiveMoneyScreen), findsOneWidget);
      expect(find.text('4+'), findsOneWidget);
      expect(find.text('계좌'), findsOneWidget);
    });

    testWidgets('식권을 끈 행사는 칩이 없다', (tester) async {
      await open(tester, const EventDetailScreen(eventId: 1), myEvents: 1);
      await tester.tap(find.text('장부 작성'));
      await tester.pumpAndSettle();
      expect(find.byType(ReceiveMoneyScreen), findsOneWidget);
      expect(find.text('4+'), findsNothing);
      expect(find.text('계좌'), findsNothing);
    });

    testWidgets('설정 전인 행사는 행사 설정(구분 · 식권 · 결제 방법)을 먼저 묻는다', (tester) async {
      await open(tester, const EventDetailScreen(eventId: 1),
          event: _myEvent(settings: false), myEvents: 1);
      await tester.tap(find.text('장부 작성'));
      await tester.pumpAndSettle();
      expect(find.byType(ReceptionFormScreen), findsOneWidget);
      expect(find.text('내 행사 · 내 결혼식'), findsOneWidget);
      // 행사 이름 · 받는 사람은 묻지 않는다
      expect(find.text('행사 이름'), findsNothing);
      expect(find.text('받는 사람 이름'), findsNothing);
      expect(find.text('받기 시작'), findsOneWidget);
    });
  });

  /// 행사 만들기 화면에서 '누구 행사예요?'를 고른다
  Future<void> whose(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  group('내 행사가 생기는 입구: [내 행사]를 고르는 순간 결제 화면 (내 행사 1개 · 무료)', () {
    testWidgets('행사 탭 \'내 행사 + 추가\' → 누르는 순간 결제 화면, \'다른 사람 행사 + 추가\' → 질문 없이 만들기',
        (tester) async {
      await open(tester, const MyEventsScreen(), myEvents: 1);
      expect(find.text('+ 새 행사 만들기'), findsNothing);
      // 첫 묶음(내 행사)의 [+ 추가]
      await tester.tap(find.text('+ 추가').first);
      await tester.pumpAndSettle();
      expect(find.byType(PaywallScreen), findsOneWidget);
      expect(find.text('무료 버전은 내 행사를 1개까지 만들 수 있어요.'), findsOneWidget);
      await tester.tap(find.text('나중에 할게요'));
      await tester.pumpAndSettle();
      expect(find.byType(ReceptionFormScreen), findsNothing);

      await tester.tap(find.text('+ 추가').last);
      await tester.pumpAndSettle();
      expect(find.byType(PaywallScreen), findsNothing);
      expect(find.byType(ReceptionFormScreen), findsOneWidget);
      // '다른 사람 행사'가 이미 골라져 있다
      expect(find.text('받는 사람 이름'), findsOneWidget);
    });

    testWidgets('내 행사가 없으면 \'내 행사 + 추가\'는 결제 화면 없이 내 행사로 골라진 채 열린다',
        (tester) async {
      await open(tester, const MyEventsScreen(), myEvents: 0);
      await tester.tap(find.text('+ 추가').first);
      await tester.pumpAndSettle();
      expect(find.byType(PaywallScreen), findsNothing);
      expect(find.byType(ReceptionFormScreen), findsOneWidget);
      expect(find.text('받는 사람 이름'), findsNothing);
      expect(find.text('받은 손님이 사람 탭에도 들어가요 · 받은 만큼 챙기기 · 통계'), findsOneWidget);
    });

    testWidgets('받은 돈 적기 [+ 새 행사 만들기]도 같다', (tester) async {
      await open(tester, const PickEventScreen(), myEvents: 1);
      expect(find.text('어느 행사에 적을까요?'), findsOneWidget);
      await tester.tap(find.text('새 행사 만들기'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallScreen), findsNothing);
      await whose(tester, '내 행사');
      expect(find.byType(PaywallScreen), findsOneWidget);
      await tester.tap(find.text('나중에 할게요'));
      await tester.pumpAndSettle();
      await whose(tester, '다른 사람 행사');
      expect(find.byType(PaywallScreen), findsNothing);
    });

    testWidgets('내 행사가 없으면 결제 화면 없이 내 행사를 고르고, 받는 사람 이름은 묻지 않는다',
        (tester) async {
      await open(tester, const ReceptionFormScreen());
      await whose(tester, '내 행사');
      expect(find.byType(PaywallScreen), findsNothing);
      expect(find.text('받는 사람 이름'), findsNothing);
      expect(find.text('행사 이름'), findsOneWidget);
    });

  });

  group('받은 돈 적기: 어느 행사에 적을까요?', () {
    Widget opener() => Consumer(
        builder: (context, ref, _) => Scaffold(
            body: TextButton(
                onPressed: () => openReceiveMoney(context, ref),
                child: const Text('열기'))));

    testWidgets('행사가 없으면 바로 행사 만들기, 뒤로 가면 원래 화면', (tester) async {
      final repo = await open(tester, opener());
      repo.event = null;
      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();
      expect(find.byType(PickEventScreen), findsNothing);
      expect(find.byType(ReceptionFormScreen), findsOneWidget);
      expect(find.text('누구 행사예요?'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('열기'), findsOneWidget);
    });

    testWidgets('내 행사 · 다른 사람 행사가 최근 순으로, 종류 표시와 함께', (tester) async {
      final repo = await open(tester, opener(), myEvents: 1);
      repo.receptions = [
        ReceptionSummary(
            Reception(
              id: 'r1',
              title: '누나 결혼식',
              eventType: '결혼',
              date: DateTime(2026, 12, 26),
              sides: const ['신랑측'],
              operatorName: '나',
              startedAt: DateTime(2026, 12, 26),
            ),
            3,
            150000),
      ];
      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();
      expect(find.byType(PickEventScreen), findsOneWidget);
      final other = tester.getTopLeft(find.text('누나 결혼식')).dy;
      final mine = tester.getTopLeft(find.text('내 결혼식')).dy;
      expect(other < mine, isTrue, reason: '12월 26일 행사가 위');
      expect(find.text('내 행사'), findsOneWidget);
      expect(find.text('다른 사람 행사'), findsOneWidget);

      // 내 행사를 고른 뒤 뒤로 가면 목록으로
      await tester.tap(find.text('내 결혼식'));
      await tester.pumpAndSettle();
      expect(find.byType(ReceiveMoneyScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('멈추기'));
      await tester.pumpAndSettle();
      expect(find.text('어느 행사에 적을까요?'), findsOneWidget);

      // 새 행사 만들기 → 뒤로 → 목록
      await tester.tap(find.text('새 행사 만들기'));
      await tester.pumpAndSettle();
      expect(find.byType(ReceptionFormScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('어느 행사에 적을까요?'), findsOneWidget);
    });
  });

  group('한도 상태 (테스트 메뉴)', () {
    Future<ProviderContainer> make(Map<String, Object> prefsValues) async {
      SharedPreferences.setMockInitialValues(
          {for (final e in prefsValues.entries) 'flutter.${e.key}': e.value});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(prefs),
        repositoryProvider.overrideWithValue(_FakeRepository(31)),
      ]);
      addTearDown(container.dispose);
      return container;
    }

    test('스위치를 끄면 실제 구매가 없을 때 무료로 본다', () async {
      final c = await make({PrefKeys.devProOverride: false});
      final status = await c.read(limitStatusProvider.future);
      expect(status.isPro, isFalse);
      expect(status.basis, '테스트 스위치');
      expect(status.people, 31);
      expect(status.summary, contains('사람 31명 / 무료 50명'));
    });

    test('스위치를 쓰지 않으면 실제 구매 여부를 따른다', () async {
      final none = await make({});
      expect((await none.read(limitStatusProvider.future)).basis, '구매 없음');
      expect(none.read(isProProvider), isFalse);
      final bought = await make({PrefKeys.proPurchased: true});
      expect((await bought.read(limitStatusProvider.future)).basis,
          'Google Play 구매');
      expect(bought.read(isProProvider), isTrue);
    });

    test('구매 기록이 있어도 스위치를 끄면 무료로 본다', () async {
      final c = await make(
          {PrefKeys.proPurchased: true, PrefKeys.devProOverride: false});
      expect(c.read(isProProvider), isFalse);
    });
  });

  group('추가 T: 공유 · 다운로드 아이콘 · 행사 탭', () {
    IconButton icon(WidgetTester tester, String tooltip) => tester.widget<IconButton>(
        find.ancestor(of: find.byTooltip(tooltip), matching: find.byType(IconButton)).first);

    testWidgets('행사 상세: 손님 0명이면 회색 · 동작 없음, 기록이 생기면 바로 켜진다 (isPro 꺼짐)',
        (tester) async {
      final repo = await open(tester, const EventDetailScreen(eventId: 1), myEvents: 1, people: 0);
      expect(find.text('장부 보내기'), findsNothing);
      expect(find.text('엑셀 파일'), findsNothing);
      expect(icon(tester, '공유하기').onPressed, isNull);
      expect(icon(tester, '폰에 저장').onPressed, isNull);

      repo.people.add(Person(id: 1, name: '김철수', createdAt: DateTime(2026)));
      repo.records.add(GiftRecord(personId: 1, eventId: 1, direction: '받음',
          amount: 50000, date: DateTime(2026, 10, 11)));
      ProviderScope.containerOf(tester.element(find.byType(EventDetailScreen)))
          .read(dbVersionProvider.notifier)
          .bump();
      await tester.pumpAndSettle();
      expect(icon(tester, '공유하기').onPressed, isNotNull);
      expect(icon(tester, '폰에 저장').onPressed, isNotNull);

      // 결제 화면 없이 선택창이 열린다
      await tester.tap(find.byTooltip('폰에 저장'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallScreen), findsNothing);
      expect(find.text('내 결혼식 · 1명'), findsOneWidget);
      expect(find.textContaining('엑셀 파일'), findsOneWidget);
      expect(find.text('메모장에서 열리는 .txt'), findsOneWidget);
      expect(find.text('표로 정리 · .xlsx'), findsOneWidget);
      // 취소 줄 없이 오른쪽 위 X로 닫는다
      expect(find.text('취소'), findsNothing);
      await tester.tap(find.byTooltip('닫기'));
      await tester.pumpAndSettle();
      expect(find.text('표로 정리 · .xlsx'), findsNothing);
    });

    testWidgets('행사 탭(행사가 있을 때): 묶음 제목 옆 개수 · 합계, 오른쪽 위는 (?) · 설정만',
        (tester) async {
      await open(tester, const MyEventsScreen(), myEvents: 1);
      expect(find.text('+ 새 행사 만들기'), findsNothing);
      expect(find.text('1개 · 0원'), findsOneWidget);
      // 비어 있는 묶음도 제목 줄과 [+ 추가]가 보인다
      expect(find.text('다른 사람 행사'), findsOneWidget);
      expect(find.text('0개 · 0원'), findsOneWidget);
      expect(find.text('+ 추가'), findsNWidgets(2));
      expect(find.textContaining('가져오기'), findsNothing);
      // v1: 행사 탭에는 공유 · 다운로드 아이콘이 없다 (행사 상세에서 그 행사 하나만)
      expect(find.byTooltip('공유하기'), findsNothing);
      expect(find.byTooltip('폰에 저장'), findsNothing);
      expect(find.byTooltip('도움말'), findsNothing); // 12-01: (?) 없음
      expect(find.byTooltip('설정'), findsOneWidget);
    });

    testWidgets('행사 탭(행사가 없을 때): 빈 화면 그대로, 회색 공유 · 다운로드 아이콘도 없음',
        (tester) async {
      final repo = await open(tester, const MyEventsScreen(), myEvents: 0);
      repo.event = null; // 행사가 하나도 없는 상태로 다시 읽기
      ProviderScope.containerOf(tester.element(find.byType(MyEventsScreen)))
          .read(dbVersionProvider.notifier)
          .bump();
      await tester.pumpAndSettle();
      expect(find.text('아직 행사가 없어요.'), findsOneWidget);
      expect(find.byTooltip('공유하기'), findsNothing);
      expect(find.byTooltip('폰에 저장'), findsNothing);
      expect(find.byTooltip('설정'), findsOneWidget);
    });
  });

  group('추가 W: 내 행사 한도 결함', () {
    testWidgets('[받기 시작]을 빠르게 여러 번 눌러도 내 행사는 하나만 생긴다', (tester) async {
      final repo = await open(tester, const ReceptionFormScreen(whose: true),
          myEvents: 0);
      await tester.enterText(find.byType(TextField).first, '우리 결혼식');
      for (final t in ['식권 기록 안 함', '현금만']) {
        await tester.ensureVisible(find.text(t));
        await tester.tap(find.text(t));
        await tester.pumpAndSettle();
      }
      final start = find.widgetWithText(FilledButton, '받기 시작');
      await tester.ensureVisible(start);
      await tester.tap(start);
      await tester.tap(start, warnIfMissed: false);
      await tester.tap(start, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(repo.insertedEvents.where((e) => e.isMine).length, 1);
      expect(find.byType(PaywallScreen), findsNothing);
    });

    testWidgets('이미 내 행사가 1개면 [내 행사]를 고르는 순간 결제 화면, 닫으면 선택이 비어 있다',
        (tester) async {
      final repo = await open(tester, const ReceptionFormScreen(), myEvents: 1);
      await tester.tap(find.text('다른 사람 행사'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('내 행사'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallScreen), findsOneWidget);
      await tester.tap(find.text('나중에 할게요'));
      await tester.pumpAndSettle();
      // '누구 행사예요?' 선택이 비어 있어 [받기 시작]을 누를 수 없다
      await tester.drag(find.byType(ListView).first, const Offset(0, -1500));
      await tester.pumpAndSettle();
      expect(
          tester.widget<FilledButton>(find.widgetWithText(FilledButton, '받기 시작'))
              .onPressed,
          isNull);
      expect(repo.insertedEvents, isEmpty);
    });

    testWidgets('프로면 내 행사가 있어도 결제 화면 없이 만든다', (tester) async {
      final repo = await open(tester, const ReceptionFormScreen(),
          myEvents: 3, pro: true);
      await tester.tap(find.text('내 행사'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallScreen), findsNothing);
      await tester.enterText(find.byType(TextField).first, '둘째 돌잔치');
      for (final t in ['식권 기록 안 함', '현금만']) {
        await tester.ensureVisible(find.text(t));
        await tester.tap(find.text(t));
        await tester.pumpAndSettle();
      }
      final start = find.widgetWithText(FilledButton, '받기 시작');
      await tester.ensureVisible(start);
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(repo.insertedEvents.single.isMine, isTrue);
    });
  });

  group('추가 AG: 내 행사를 고르면 사람 한도 안내 상자', () {
    const notice = '무료는 사람 50명까지예요. 손님이 많으면 평생 4,900원으로 제한 없이 쓸 수 있어요';
    testWidgets('무료 · [내 행사]에서만 보이고, [다른 사람 행사]에서는 없다', (tester) async {
      await open(tester, const ReceptionFormScreen(), myEvents: 0);
      expect(find.text(notice), findsNothing); // 아직 고르지 않음
      await tester.tap(find.text('내 행사'));
      await tester.pumpAndSettle();
      expect(find.text(notice), findsOneWidget);
      // 기존 두 줄 안내 바로 아래
      expect(tester.getTopLeft(find.text(notice)).dy,
          greaterThan(tester.getTopLeft(find.text('저장한 뒤에는 바꿀 수 없어요')).dy));
      await tester.tap(find.text('다른 사람 행사'));
      await tester.pumpAndSettle();
      expect(find.text(notice), findsNothing);
    });

    testWidgets('행사 탭 \'내 행사 + 추가\'로 바로 들어와도 보인다', (tester) async {
      await open(tester, const ReceptionFormScreen(whose: true), myEvents: 0);
      expect(find.text(notice), findsOneWidget);
    });

    testWidgets('프로면 보이지 않는다', (tester) async {
      await open(tester, const ReceptionFormScreen(whose: true), myEvents: 0, pro: true);
      expect(find.text(notice), findsNothing);
    });
  });

  group('추가 AH(4-1): 엑셀 장부 가져오기는 v1에서 숨김', () {
    testWidgets('스위치를 끄면(기본) 행사 탭 어디에도 가져오기 입구가 없다', (tester) async {
      await open(tester, const MyEventsScreen(), myEvents: 1);
      expect(find.text('가져오기'), findsNothing);
      expect(find.text('엑셀 장부 가져오기'), findsNothing);
    });

    testWidgets('테스트 메뉴 스위치를 켜면 \'가져오기 · + 추가\', 누르면 안내 화면', (tester) async {
      await open(tester, const MyEventsScreen(),
          myEvents: 1, extraPrefs: {PrefKeys.devExcelImport: true});
      expect(find.text('가져오기'), findsOneWidget);
      expect(tester.getTopLeft(find.text('가져오기')).dx,
          lessThan(tester.getTopLeft(find.text('+ 추가').first).dx));
      await tester.tap(find.text('가져오기'));
      await tester.pumpAndSettle();
      expect(find.text('엑셀 장부 가져오기'), findsOneWidget);
      expect(find.text('파일 고르기'), findsOneWidget);
      expect(find.textContaining('카톡 파일은 보관 기간이 지나면'), findsOneWidget);
    });

    testWidgets('빈 화면: 스위치를 켜면 안내 + \'엑셀 장부 가져오기\'', (tester) async {
      final repo = await open(tester, const MyEventsScreen(),
          myEvents: 0, extraPrefs: {PrefKeys.devExcelImport: true});
      repo.event = null;
      ProviderScope.containerOf(tester.element(find.byType(MyEventsScreen)))
          .read(dbVersionProvider.notifier)
          .bump();
      await tester.pumpAndSettle();
      expect(find.text('아직 행사가 없어요.'), findsOneWidget);
      expect(find.text('가족 · 친구가 적어 준 장부 엑셀이 있나요?'), findsOneWidget);
      expect(find.text('엑셀 장부 가져오기'), findsOneWidget);
    });

    testWidgets('미리보기(무료 · 사람 48명): 한도 안내 + [프로로 n명 모두 가져오기] → 결제 화면, 닫으면 그대로', (tester) async {
      final ledger = ImportedLedger(
        fileName: '경조사장부_누나 결혼식_20261226.xlsx',
        title: '누나 결혼식',
        type: '결혼',
        date: DateTime(2026, 12, 26),
        operatorName: '송희강',
        sides: const ['신랑측'],
        guests: [
          for (var i = 0; i < 5; i++)
            ImportedGuest(name: '새손님$i', amount: 50000, side: '신랑측'),
        ],
      );
      await open(tester, ExcelImportPreviewScreen(ledger: ledger), people: 48, myEvents: 0);
      expect(find.text('5명 · 250,000원'), findsOneWidget);
      expect(find.text('외 2명'), findsOneWidget);
      expect(find.text("'내 행사'로 저장되고 손님이 사람 탭에 들어가요."), findsOneWidget);
      expect(find.text('무료는 사람 50명까지라 지금 2명만 더 넣을 수 있어요'), findsOneWidget);
      expect(find.text('가져오기'), findsNothing);
      await tester.ensureVisible(find.text('프로로 5명 모두 가져오기'));
      await tester.tap(find.text('프로로 5명 모두 가져오기'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallScreen), findsOneWidget);
      await tester.tap(find.text('나중에 할게요'));
      await tester.pumpAndSettle();
      expect(find.byType(ExcelImportPreviewScreen), findsOneWidget);
      expect(find.text('누나 결혼식'), findsOneWidget);
    });

    testWidgets('미리보기(무료 · 내 행사 1개): "무료는 내 행사 1개까지예요"', (tester) async {
      final ledger = ImportedLedger(
        fileName: 'a.xlsx',
        title: '누나 결혼식',
        type: '결혼',
        date: DateTime(2026, 12, 26),
        guests: const [ImportedGuest(name: '새손님', amount: 50000)],
      );
      await open(tester, ExcelImportPreviewScreen(ledger: ledger), people: 0, myEvents: 1);
      expect(find.text('무료는 내 행사 1개까지예요'), findsOneWidget);
      expect(find.text('프로로 1명 모두 가져오기'), findsOneWidget);
    });
  });
}
