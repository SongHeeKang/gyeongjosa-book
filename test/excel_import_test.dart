// 엑셀 장부 가져오기 (기획서 4-1): 읽기 · 저장 · 한도 · 같은 이름 · 중복
import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gyeongjosa/data/database_helper.dart';
import 'package:gyeongjosa/data/repository.dart';
import 'package:gyeongjosa/models/constants.dart';
import 'package:gyeongjosa/models/event.dart';
import 'package:gyeongjosa/models/gift_record.dart';
import 'package:gyeongjosa/models/person.dart';
import 'package:gyeongjosa/models/reception.dart';
import 'package:gyeongjosa/services/excel_import_service.dart';
import 'package:gyeongjosa/services/export_service.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// 다른 사람 행사 312명 (신랑측 · 신부측, 현금 · 계좌, 식권)
ReceptionPackage bigReception({int count = 312}) => ReceptionPackage(
      Reception(
        id: 'r1',
        title: '누나 결혼식',
        eventType: '결혼',
        date: DateTime(2026, 12, 26),
        sides: const ['신랑측', '신부측'],
        operatorName: '송희강',
        startedAt: DateTime(2026, 12, 26, 11),
      ),
      [
        for (var i = 0; i < count; i++)
          ReceptionEntry(
            id: 'e$i',
            receptionId: 'r1',
            name: '손님${i.toString().padLeft(3, '0')}',
            amount: 50000 + (i % 3) * 50000,
            side: i.isEven ? '신랑측' : '신부측',
            method: i % 4 == 0 ? ReceptionDefaults.transfer : ReceptionDefaults.cash,
            mealTickets: 1 + i % 2,
            memo: i == 0 ? '봉투 2개' : null,
            createdAt: DateTime(2026, 12, 26, 12).add(Duration(minutes: i)),
          ),
      ],
    );

Uint8List exported(ReceptionPackage p) =>
    ExportService.buildLedger(LedgerExcel.fromReception(p), now: DateTime(2026, 12, 27));

void main() {
  setUpAll(() => initializeDateFormatting('ko_KR'));

  group('읽기', () {
    test('행사 상세에서 내보낸 312명 장부를 그대로 읽는다 (원본과 같은 값)', () {
      final p = bigReception();
      final l = ExcelImportService.read(exported(p), '경조사장부_누나 결혼식_20261226.xlsx');
      expect(l.title, '누나 결혼식');
      expect(l.titleGuessed, isFalse);
      expect(l.type, '결혼');
      expect(l.date, DateTime(2026, 12, 26));
      expect(l.dateGuessed, isFalse);
      expect(l.operatorName, '송희강');
      expect(l.count, 312);
      expect(l.total, p.totals.amount);
      expect(l.mealTickets, p.totals.mealTickets);
      expect(l.sides, ['신랑측', '신부측']);
      expect(l.sideTotals.first.$2, p.totalsFor('신랑측').count);
      expect(l.sideTotals.first.$3, p.totalsFor('신랑측').amount);
      expect(l.totalFor(ReceptionDefaults.transfer),
          p.totalsForMethod(ReceptionDefaults.transfer).amount);
      expect(l.unreadable, 0);
      final first = l.guests.firstWhere((g) => g.name == '손님000');
      expect(first.memo, '봉투 2개');
      expect(first.method, ReceptionDefaults.transfer);
    });

    test('주고받은 내역 엑셀 · 다른 엑셀 · 엑셀이 아닌 파일은 안내 문구와 함께 거절', () {
      final history = ExportService.buildHistory(
          records: [
            GiftRecord(id: 1, personId: 1, direction: '보냄', amount: 1000,
                date: DateTime(2026), personName: '김철수'),
          ],
          people: [Person(id: 1, name: '김철수', createdAt: DateTime(2026))],
          events: const <Event>[],
          now: DateTime(2026));
      expect(
          () => ExcelImportService.read(history, 'a.xlsx'),
          throwsA(isA<ExcelImportException>().having(
              (e) => e.message, 'message', ExcelImportService.historyMessage)));

      final other = Excel.createExcel();
      other['Sheet1'].appendRow([TextCellValue('가계부'), TextCellValue('식비')]);
      expect(
          () => ExcelImportService.read(Uint8List.fromList(other.save()!), 'b.xlsx'),
          throwsA(isA<ExcelImportException>().having(
              (e) => e.message, 'message', ExcelImportService.notOursMessage)));
      expect(() => ExcelImportService.read(Uint8List.fromList([1, 2, 3]), 'c.xlsx'),
          throwsA(isA<ExcelImportException>()));
    });

    test('[정보] 시트가 없는 파일(구글 시트에서 다시 저장): 열 제목으로 읽고, 행사 이름은 파일 이름 · 날짜는 오늘', () {
      final book = Excel.createExcel();
      final sheet = book['명단'];
      book.delete('Sheet1');
      // 열 순서를 바꾸고, 금액은 '50,000원' 글자
      sheet.appendRow([TextCellValue('금액'), TextCellValue('메모'), TextCellValue('이름'), TextCellValue('구분')]);
      sheet.appendRow([TextCellValue('50,000원'), TextCellValue(''), TextCellValue('김철수'), TextCellValue('신랑측')]);
      sheet.appendRow([IntCellValue(100000), TextCellValue('꽃'), TextCellValue('이영희'), TextCellValue('신부측')]);
      sheet.appendRow([TextCellValue(''), TextCellValue(''), TextCellValue('금액없음'), TextCellValue('')]);
      final l = ExcelImportService.read(Uint8List.fromList(book.save()!),
          '경조사장부_친구 결혼식_20261010.xlsx',
          today: DateTime(2026, 12, 2));
      expect(l.title, '친구 결혼식');
      expect(l.titleGuessed, isTrue);
      expect(l.type, '결혼');
      expect(l.date, DateTime(2026, 12, 2));
      expect(l.dateGuessed, isTrue);
      expect(l.count, 2);
      expect(l.total, 150000);
      expect(l.unreadable, 1);
      expect(l.guests.last.memo, '꽃');
      expect(l.sides, ['신랑측', '신부측']);
    });

    test('파일 이름에서 행사 이름 · 금액 글자 읽기', () {
      expect(ExcelImportService.titleFromFileName('경조사장부_누나 결혼식_20261226.xlsx'), '누나 결혼식');
      expect(ExcelImportService.titleFromFileName('명단.xlsx'), '명단');
      expect(ExcelImportService.parseAmount(TextCellValue('1,200,000원')), 1200000);
      expect(ExcelImportService.parseAmount(DoubleCellValue(50000)), 50000);
    });
  });

  group('저장 (DB)', () {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    late Directory dir;
    late Repository repo;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('excel_import');
      repo = Repository(DatabaseHelper.forTest(p.join(dir.path, 't.db')));
    });
    tearDown(() async {
      await (await databaseFactory.openDatabase(p.join(dir.path, 't.db'))).close();
      await dir.delete(recursive: true);
    });

    ImportedLedger small() => ExcelImportService.read(
        exported(bigReception(count: 5)), 'a.xlsx');

    test('내 행사 1개 + 받음 기록 + 사람(연결 · 새로 · 확인 필요)을 한 번에, 같은 장부는 키로 찾는다', () async {
      final existing = await repo.insertPerson(
          Person(name: '손님000', relation: '친구', createdAt: DateTime(2026)));
      await repo.insertPerson(Person(name: '손님001', createdAt: DateTime(2026)));
      final l = small();
      final same = await repo.peopleNamed(l.distinctNames.toSet());
      expect(same.keys.toSet(), {'손님000', '손님001'});

      final r = await repo.importLedger(l,
          title: l.title,
          linkTo: {'손님000': existing},
          reviewNames: {'손님001'},
          now: DateTime(2026, 12, 2, 10));
      expect(r.added, 4); // 손님001(다른 사람) + 새 이름 3명
      expect(r.linked, 1);
      final event = (await repo.getEvent(r.eventId))!;
      expect(event.isMine, isTrue);
      expect(event.title, '누나 결혼식');
      expect(event.sides, ['신랑측', '신부측']);
      expect(event.mealTicketEnabled, isTrue);
      expect(event.methodEnabled, isTrue);
      final records = await repo.recordsForEvent(r.eventId);
      expect(records.length, 5);
      expect(records.every((x) => x.direction == '받음'), isTrue);
      expect(records.every((x) => x.date == DateTime(2026, 12, 26)), isTrue);
      expect(records.fold(0, (s, x) => s + x.amount), l.total);
      // 기존 사람에 연결
      expect((await repo.recordsForPerson(existing)).single.amount, 50000);
      // '다른 사람'은 새로 만들고 확인 필요
      final people = await repo.allPeople();
      final reviewed = people.where((x) => x.name == '손님001').toList();
      expect(reviewed.length, 2);
      expect(reviewed.where((x) => x.needsReview).length, 1);
      await repo.clearPersonReview(reviewed.firstWhere((x) => x.needsReview).id!);
      expect((await repo.allPeople()).any((x) => x.needsReview), isFalse);

      final again = await repo.findImportedEvent(l.importKeyFor(l.title));
      expect(again!.event.id, r.eventId);
      expect(again.importedAt, DateTime(2026, 12, 2, 10));
    });

    test('무료 한도: 사람 50명을 넘거나 내 행사가 있으면 저장하지 않는다 (아무것도 남지 않음)', () async {
      final l = ExcelImportService.read(exported(bigReception(count: 60)), 'a.xlsx');
      await expectLater(
          repo.importLedger(l, title: l.title, maxPeople: 50, maxMyEvents: 1),
          throwsA(isA<PeopleLimitReached>()));
      expect(await repo.countPeople(), 0);
      expect(await repo.countMyEvents(), 0);
      await repo.insertEvent(Event(type: '결혼', title: '우리 결혼식',
          date: DateTime(2026), isMine: true));
      await expectLater(
          repo.importLedger(small(), title: '누나 결혼식', maxPeople: 50, maxMyEvents: 1),
          throwsA(isA<MyEventLimitReached>()));
      expect(await repo.countPeople(), 0);
      // 프로(한도 없음)는 저장
      final r = await repo.importLedger(l, title: l.title);
      expect(r.added, 60);
      expect(await repo.countMyEvents(), 2);
    });
  });
}
