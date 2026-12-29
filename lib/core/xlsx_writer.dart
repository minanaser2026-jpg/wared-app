import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'export_tables.dart';

/// ملف Excel حقيقي (xlsx) من غير أي مكتبة خارجية:
/// بنبني أجزاء الملف (XML) وبنجمعها في أرشيف مضغوط زي ما Excel بيتوقعها.
/// النصوص بتتكتب inline عشان الملف يبقى بسيط ومفتوح للقراءة.
Uint8List xlsxBytes(ExportTable t) {
  final sheetName = _sheetName(t.title);
  final rowsXml = StringBuffer();
  var rowNum = 1;

  void addRow(List<String> cells, {bool bold = false}) {
    rowsXml.write('<row r="$rowNum">');
    for (var c = 0; c < cells.length; c++) {
      final ref = '${_col(c)}$rowNum';
      final style = bold ? ' s="1"' : '';
      rowsXml.write('<c r="$ref" t="inlineStr"$style>'
          '<is><t xml:space="preserve">${_esc(cells[c])}</t></is></c>');
    }
    rowsXml.write('</row>');
    rowNum++;
  }

  addRow([t.title], bold: true);
  if (t.subtitle.isNotEmpty) addRow([t.subtitle]);
  rowNum++; // سطر فاضي
  addRow(t.headers, bold: true);
  for (final r in t.rows) {
    addRow(r);
  }
  if (t.summary.isNotEmpty) {
    rowNum++;
    for (final s in t.summary) {
      addRow([s]);
    }
  }

  final sheet = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<sheetViews><sheetView rightToLeft="1" workbookViewId="0"/></sheetViews>'
      '<sheetFormatPr defaultRowHeight="18"/>'
      '<cols><col min="1" max="${t.headers.length + 2}" width="22" customWidth="1"/></cols>'
      '<sheetData>$rowsXml</sheetData></worksheet>';

  final workbook = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<sheets><sheet name="${_esc(sheetName)}" sheetId="1" r:id="rId1"/></sheets></workbook>';

  final workbookRels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" '
      'Target="worksheets/sheet1.xml"/>'
      '<Relationship Id="rId2" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" '
      'Target="styles.xml"/></Relationships>';

  final rootRels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
      'Target="xl/workbook.xml"/></Relationships>';

  final contentTypes = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" '
      'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '<Override PartName="/xl/worksheets/sheet1.xml" '
      'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
      '<Override PartName="/xl/styles.xml" '
      'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
      '</Types>';

  final styles = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<fonts count="2">'
      '<font><sz val="11"/><name val="Calibri"/></font>'
      '<font><b/><sz val="11"/><name val="Calibri"/></font>'
      '</fonts>'
      '<fills count="2"><fill><patternFill patternType="none"/></fill>'
      '<fill><patternFill patternType="gray125"/></fill></fills>'
      '<borders count="1"><border/></borders>'
      '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
      '<cellXfs count="2">'
      '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
      '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
      '</cellXfs></styleSheet>';

  final archive = Archive();
  void add(String name, String xml) {
    final bytes = utf8.encode(xml);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  add('[Content_Types].xml', contentTypes);
  add('_rels/.rels', rootRels);
  add('xl/workbook.xml', workbook);
  add('xl/_rels/workbook.xml.rels', workbookRels);
  add('xl/styles.xml', styles);
  add('xl/worksheets/sheet1.xml', sheet);

  final encoded = ZipEncoder().encode(archive);
  return encoded is Uint8List ? encoded : Uint8List.fromList(encoded ?? const <int>[]);
}

/// اسم الشيت: ٣١ حرف كحد أقصى ومن غير الرموز اللي Excel بيرفضها.
String _sheetName(String title) {
  final clean = title.replaceAll(RegExp(r'[\[\]\:\*\?\/\\]'), ' ').trim();
  final cut = clean.length > 31 ? clean.substring(0, 31) : clean;
  return cut.isEmpty ? 'التقرير' : cut;
}

String _col(int index) {
  var i = index;
  var s = '';
  while (true) {
    s = String.fromCharCode(65 + (i % 26)) + s;
    i = i ~/ 26 - 1;
    if (i < 0) break;
  }
  return s;
}

String _esc(String v) => v
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
