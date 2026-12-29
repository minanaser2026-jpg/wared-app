import 'dart:typed_data';

import 'package:excel/excel.dart';

import 'export_tables.dart';

/// ملف Excel حقيقي (xlsx) من جدول التصدير.
/// الشيت باسم التقرير، والعناوين بخط عريض، والأرقام كنص منسّق عشان
/// تفضل زي ما هي في التطبيق (بالفواصل العشرية والعملة).
Uint8List xlsxBytes(ExportTable t) {
  final excel = Excel.createExcel();
  final sheetName = _sheetName(t.title);
  final sheet = excel[sheetName];
  if (excel.sheets.keys.contains('Sheet1') && sheetName != 'Sheet1') {
    try {
      excel.delete('Sheet1');
    } catch (_) {
      // لو مفيش غيره، بيفضل زي ما هو
    }
  }

  final headStyle = CellStyle(bold: true, horizontalAlign: HorizontalAlign.Right);
  final bodyStyle = CellStyle(horizontalAlign: HorizontalAlign.Right);

  // سطر عنوان التقرير والفترة
  final titleRow = sheet.appendRow([TextCellValue(t.title)]);
  if (titleRow >= 0) {
    sheet
        .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: titleRow))
        .cellStyle = headStyle;
  }
  if (t.subtitle.isNotEmpty) {
    sheet.appendRow([TextCellValue(t.subtitle)]);
  }
  sheet.appendRow([]);

  final headerRow = sheet.appendRow([for (final h in t.headers) TextCellValue(h)]);
  if (headerRow >= 0) {
    for (var c = 0; c < t.headers.length; c++) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: headerRow)).cellStyle =
          headStyle;
    }
  }

  for (final r in t.rows) {
    final rowIndex = sheet.appendRow([for (final v in r) TextCellValue(v)]);
    if (rowIndex >= 0) {
      for (var c = 0; c < r.length; c++) {
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rowIndex)).cellStyle =
            bodyStyle;
      }
    }
  }

  if (t.summary.isNotEmpty) {
    sheet.appendRow([]);
    for (final s in t.summary) {
      sheet.appendRow([TextCellValue(s)]);
    }
  }

  final bytes = excel.encode();
  return Uint8List.fromList(bytes ?? const <int>[]);
}

/// اسم الشيت: ٣١ حرف كحد أقصى ومن غير الرموز اللي Excel بيرفضها.
String _sheetName(String title) {
  final clean = title.replaceAll(RegExp(r'[\[\]\:\*\?\/\\]'), ' ').trim();
  final cut = clean.length > 31 ? clean.substring(0, 31) : clean;
  return cut.isEmpty ? 'التقرير' : cut;
}
