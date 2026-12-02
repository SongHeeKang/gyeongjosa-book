import 'dart:typed_data';

import 'package:excel/excel.dart';

import '../models/constants.dart';
import 'export_service.dart';
import 'format.dart';

/// 엑셀 장부 가져오기 (기획서 4-1). 행사 상세 > 공유 · 다운로드로 만든 행사 장부 엑셀(.xlsx)을 읽는다.
/// 시트 · 열 이름은 내보내기와 같은 [ExportService] 상수를 쓴다(형식은 한 곳에서 관리).
///
/// - 숨긴 [정보] 시트가 있으면 파일 종류로 판단: 행사 장부 → 읽기, 주고받은 내역 → 안내, 그 외 → 안내
/// - [정보] 시트가 없으면(구글 시트 등에서 다시 저장) [명단] 시트(없으면 첫 시트)에서
///   '이름' · '금액' 열 제목이 있는 줄을 찾아 그 아래를 읽는다(열 순서가 바뀌어도 제목으로)
/// - 행사 정보 줄을 못 읽으면 행사 이름은 파일 이름에서, 날짜는 오늘로 채운다(미리보기에서 고침)
class ExcelImportService {
  static const historyMessage =
      "이 파일은 '주고받은 내역' 엑셀이라 가져올 수 없어요. 행사 상세에서 공유한 행사 장부 엑셀을 골라 주세요.";
  static const notOursMessage =
      '경조사 장부 파일이 아니에요. 행사 상세에서 공유한 행사 장부 엑셀(.xlsx)을 골라 주세요.';

  /// 파일을 읽는다. 가져올 수 없는 파일이면 [ExcelImportException](사용자에게 보여줄 문구).
  static ImportedLedger read(Uint8List bytes, String fileName, {DateTime? today}) {
    final Excel book;
    try {
      book = Excel.decodeBytes(bytes);
    } catch (_) {
      throw const ExcelImportException(notOursMessage);
    }
    final info = book.tables[ExportService.infoSheet];
    if (info != null) {
      final kind = _infoValue(info, ExportService.infoKindLabel);
      if (kind == ExportService.kindHistory) {
        throw const ExcelImportException(historyMessage);
      }
      if (kind != ExportService.kindLedger) {
        throw const ExcelImportException(notOursMessage);
      }
    } else if (book.tables.containsKey(ExportService.historySheet) &&
        !book.tables.containsKey(ExportService.ledgerSheet)) {
      // [정보] 시트를 잃은 주고받은 내역 파일 (구글 시트에서 다시 저장 등)
      throw const ExcelImportException(historyMessage);
    }
    final sheet = book.tables[ExportService.ledgerSheet] ??
        (book.tables.isEmpty ? null : book.tables.values.first);
    if (sheet == null) throw const ExcelImportException(notOursMessage);
    return _readLedger(sheet, fileName, today ?? DateTime.now());
  }

  static ImportedLedger _readLedger(Sheet sheet, String fileName, DateTime today) {
    final rows = sheet.rows;
    // 열 제목 줄: '이름'과 '금액'이 모두 있는 첫 줄
    var headerRow = -1;
    for (var r = 0; r < rows.length; r++) {
      final texts = [for (final c in rows[r]) cellText(c?.value)];
      if (texts.contains(ExportService.colName) &&
          texts.contains(ExportService.colAmount)) {
        headerRow = r;
        break;
      }
    }
    if (headerRow < 0) throw const ExcelImportException(notOursMessage);
    final header = [for (final c in rows[headerRow]) cellText(c?.value)];
    int col(String title) => header.indexOf(title);
    final cName = col(ExportService.colName);
    final cAmount = col(ExportService.colAmount);
    final cSide = col(ExportService.colSide);
    final cMethod = col(ExportService.colMethod);
    final cMeals = col(ExportService.colMeals);
    final cMemo = col(ExportService.colMemo);

    // 행사 정보: 열 제목 줄 위에서 '행사 이름' 제목이 있는 줄, 그 다음 줄이 값
    final infoValues = <String, String>{};
    for (var r = 0; r < headerRow; r++) {
      final labels = [for (final c in rows[r]) cellText(c?.value)];
      if (!labels.contains(ExportService.labelTitle) || r + 1 >= rows.length) {
        continue;
      }
      final values = rows[r + 1];
      for (var i = 0; i < labels.length; i++) {
        if (labels[i].isEmpty) continue;
        infoValues[labels[i]] = i < values.length ? cellText(values[i]?.value) : '';
      }
      break;
    }

    String at(List<Data?> row, int c) =>
        c < 0 || c >= row.length ? '' : cellText(row[c]?.value);

    final guests = <ImportedGuest>[];
    var unreadable = 0;
    for (var r = headerRow + 1; r < rows.length; r++) {
      final row = rows[r];
      if (row.every((c) => cellText(c?.value).isEmpty)) continue; // 완전히 빈 줄
      final name = at(row, cName);
      final amount =
          parseAmount(cAmount < row.length ? row[cAmount]?.value : null);
      if (name.isEmpty || amount == null || amount <= 0) {
        unreadable++;
        continue;
      }
      final mealsText = at(row, cMeals);
      final method = at(row, cMethod);
      guests.add(ImportedGuest(
        name: name,
        amount: amount,
        side: at(row, cSide),
        method: method.isEmpty
            ? ''
            : (method.contains('계좌') ? ReceptionDefaults.transfer : ReceptionDefaults.cash),
        mealTickets: mealsText.isEmpty ? null : int.tryParse(mealsText.replaceAll(RegExp(r'[^0-9]'), '')),
        memo: at(row, cMemo),
      ));
    }

    final titleRaw = infoValues[ExportService.labelTitle] ?? '';
    final dateRaw = infoValues[ExportService.labelDate] ?? '';
    final parsedDate = DateTime.tryParse(dateRaw);
    final sides = <String>[
      for (final s in (infoValues[ExportService.labelSides] ?? '').split(','))
        if (s.trim().isNotEmpty) s.trim(),
    ];
    for (final g in guests) {
      if (g.side.isNotEmpty && !sides.contains(g.side)) sides.add(g.side);
    }
    final type = infoValues[ExportService.labelType] ?? '';
    return ImportedLedger(
      fileName: fileName,
      title: titleRaw.isNotEmpty ? titleRaw : titleFromFileName(fileName),
      titleGuessed: titleRaw.isEmpty,
      type: EventTypes.all.contains(type) ? type : guessType(titleRaw.isNotEmpty ? titleRaw : fileName),
      date: parsedDate == null ? dateOnly(today) : dateOnly(parsedDate),
      dateGuessed: parsedDate == null,
      operatorName: infoValues[ExportService.labelOperator] ?? '',
      place: infoValues[ExportService.labelPlace] ?? '',
      memo: infoValues[ExportService.labelMemo] ?? '',
      sides: sides,
      guests: guests,
      unreadable: unreadable,
    );
  }

  /// [정보] 시트에서 [label] 오른쪽 값
  static String _infoValue(Sheet sheet, String label) {
    for (final row in sheet.rows) {
      if (row.isNotEmpty && cellText(row.first?.value) == label) {
        return row.length > 1 ? cellText(row[1]?.value) : '';
      }
    }
    return '';
  }

  /// 칸 값을 글자로 (숫자는 소수점 없이)
  static String cellText(CellValue? v) => switch (v) {
        null => '',
        TextCellValue() => v.value.toString().trim(),
        IntCellValue() => '${v.value}',
        DoubleCellValue() =>
          v.value == v.value.roundToDouble() ? '${v.value.round()}' : '${v.value}',
        _ => v.toString().trim(),
      };

  /// 금액: 숫자 칸 또는 '50,000' · '50,000원' 같은 글자 칸
  static int? parseAmount(CellValue? v) => switch (v) {
        null => null,
        IntCellValue() => v.value,
        DoubleCellValue() => v.value.round(),
        _ => int.tryParse(cellText(v).replaceAll(RegExp(r'[,\s원]'), '')),
      };

  /// '경조사장부_누나 결혼식_20261226.xlsx' → '누나 결혼식'
  static String titleFromFileName(String fileName) {
    var name = fileName.replaceAll(RegExp(r'\.xlsx$', caseSensitive: false), '');
    name = name.replaceFirst(RegExp(r'^경조사장부_'), '');
    name = name.replaceFirst(RegExp(r'_\d{8}$'), '');
    name = name.trim();
    return name.isEmpty ? '가져온 장부' : name;
  }

  /// 행사 이름으로 종류를 짐작한다 (정보 줄을 못 읽었을 때)
  static String guessType(String title) {
    if (title.contains('결혼')) return '결혼';
    if (title.contains('장례') || title.contains('부고') || title.contains('발인')) {
      return '장례';
    }
    if (title.contains('돌')) return '돌';
    if (title.contains('생일') || title.contains('칠순') || title.contains('환갑')) {
      return '생일';
    }
    if (title.contains('개업')) return '개업';
    return '기타';
  }
}

class ExcelImportException implements Exception {
  const ExcelImportException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// 엑셀에서 읽은 손님 한 명
class ImportedGuest {
  const ImportedGuest({
    required this.name,
    required this.amount,
    this.side = '',
    this.method = '',
    this.mealTickets,
    this.memo = '',
  });
  final String name;
  final int amount;
  final String side;

  /// [ReceptionDefaults.cash] · [ReceptionDefaults.transfer], 열이 비었으면 ''
  final String method;
  final int? mealTickets;
  final String memo;
}

/// 엑셀에서 읽은 행사 장부 (미리보기 · 저장의 재료)
class ImportedLedger {
  const ImportedLedger({
    required this.fileName,
    required this.title,
    required this.type,
    required this.date,
    required this.guests,
    this.titleGuessed = false,
    this.dateGuessed = false,
    this.operatorName = '',
    this.place = '',
    this.memo = '',
    this.sides = const [],
    this.unreadable = 0,
  });

  final String fileName;
  final String title;
  final bool titleGuessed;
  final String type;
  final DateTime date;
  final bool dateGuessed;
  final String operatorName;
  final String place;
  final String memo;
  final List<String> sides;
  final List<ImportedGuest> guests;

  /// 이름이나 금액이 비어 건너뛴 줄 수
  final int unreadable;

  int get count => guests.length;
  int get total => guests.fold(0, (s, g) => s + g.amount);
  int get mealTickets => guests.fold(0, (s, g) => s + (g.mealTickets ?? 0));
  bool get mealTicketEnabled => guests.any((g) => g.mealTickets != null);
  bool get methodEnabled => guests.any((g) => g.method.isNotEmpty);
  int totalFor(String method) =>
      guests.where((g) => g.method == method).fold(0, (s, g) => s + g.amount);

  /// 구분별 (인원, 금액). 구분이 없으면 빈 목록
  List<(String, int, int)> get sideTotals => [
        for (final s in sides)
          (
            s,
            guests.where((g) => g.side == s).length,
            guests.where((g) => g.side == s).fold(0, (a, g) => a + g.amount),
          ),
      ];

  /// 손님 이름 (중복 없이, 파일 순서)
  List<String> get distinctNames => {for (final g in guests) g.name}.toList();

  /// 같은 장부를 두 번 가져오지 않게: 행사 이름 · 날짜 · 인원 · 총액
  String importKeyFor(String title) => '$title|${toDbDate(date)}|$count|$total';

  ImportedLedger copyWith({String? title, DateTime? date}) => ImportedLedger(
        fileName: fileName,
        title: title ?? this.title,
        titleGuessed: titleGuessed,
        type: type,
        date: date ?? this.date,
        dateGuessed: dateGuessed && date == null,
        operatorName: operatorName,
        place: place,
        memo: memo,
        sides: sides,
        guests: guests,
        unreadable: unreadable,
      );
}
