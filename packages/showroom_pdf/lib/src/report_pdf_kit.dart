import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class PdfReportRow {
  const PdfReportRow(this.label, this.value, {this.detail});
  final String label;
  final String value;
  final String? detail;
}

class PdfReportSection {
  const PdfReportSection(this.title, this.rows);
  final String title;
  final List<PdfReportRow> rows;
}

class PdfReportData {
  const PdfReportData(
      {required this.title,
      required this.period,
      required this.showroom,
      required this.asOf,
      required this.summary,
      required this.sections,
      this.logo,
      this.font});
  final String title;
  final String period;
  final String showroom;
  final String asOf;
  final List<PdfReportRow> summary;
  final List<PdfReportSection> sections;
  final Uint8List? logo;
  final ByteData? font;
}

abstract final class ReportPdfKit {
  /// Normalizes Unicode characters that built-in PDF Helvetica fonts cannot
  /// render (en-dash, em-dash, middle dot, bullets, smart quotes, etc.) to
  /// clean ASCII so viewers never draw crossed-out missing-glyph boxes.
  static String safeText(String input) {
    if (input.isEmpty) return input;
    return input
        .replaceAll('\u2013', '-') // en-dash
        .replaceAll('\u2014', '-') // em-dash
        .replaceAll('\u2212', '-') // minus sign
        .replaceAll(' \u00B7 ', ' | ') // spaced middle dot
        .replaceAll('\u00B7', ' | ') // middle dot
        .replaceAll('\u2022', '*') // bullet
        .replaceAll('\u2026', '...') // ellipsis
        .replaceAll('\u2018', "'")
        .replaceAll('\u2019', "'")
        .replaceAll('\u201C', '"')
        .replaceAll('\u201D', '"')
        .replaceAll('\u00A0', ' ') // non-breaking space
        .replaceAll(RegExp(r'[^\x20-\x7E\n\r\t]'), '-');
  }

  static Future<Uint8List> build(PdfReportData data) async {
    final document = pw.Document();
    addTo(document, data);
    return document.save();
  }

  static void addTo(pw.Document document, PdfReportData data) {
    final logo = data.logo == null ? null : pw.MemoryImage(data.logo!);
    final font = data.font == null ? null : pw.Font.ttf(data.font!);
    document.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      maxPages: 300,
      margin: const pw.EdgeInsets.all(32),
      theme: font == null ? null : pw.ThemeData.withFont(base: font),
      header: (_) =>
          header(data.title, data.period, data.showroom, logo, data.asOf),
      footer: footer,
      build: (_) => [
        if (data.summary.isNotEmpty) ...[
          sectionTitle('Summary'),
          table(data.summary)
        ],
        for (final section in data.sections) ...[
          pw.SizedBox(height: 12),
          sectionTitle(section.title),
          if (section.rows.isNotEmpty) table(section.rows),
        ],
      ],
    ));
  }

  static pw.Widget sectionTitle(String text) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Text(safeText(text),
          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)));

  static pw.Table table(List<PdfReportRow> rows) => pw.Table(
        columnWidths: {
          0: const pw.FlexColumnWidth(3),
          1: const pw.FlexColumnWidth(1.3)
        },
        border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.4),
        children: [
          pw.TableRow(
              repeat: true,
              decoration:
                  const pw.BoxDecoration(color: PdfColor.fromInt(0xFF0A0E17)),
              children: [
                _cell('Details', header: true),
                _cell('Value', header: true, right: true),
              ]),
          for (final (index, row) in rows.indexed)
            pw.TableRow(
                decoration: index.isEven
                    ? const pw.BoxDecoration(color: PdfColors.grey50)
                    : null,
                children: [
                  _cell(
                      row.detail == null
                          ? row.label
                          : '${row.label}\n${row.detail}',
                      header: false),
                  _cell(row.value, header: false, right: true)
                ]),
        ],
      );

  static pw.Widget _cell(String text,
          {required bool header, bool right = false}) =>
      pw.Padding(
          padding: const pw.EdgeInsets.all(7),
          child: pw.Text(safeText(text),
              textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
              style: pw.TextStyle(
                  fontSize: 9,
                  color: header ? PdfColors.white : PdfColors.grey900,
                  fontWeight:
                      header ? pw.FontWeight.bold : pw.FontWeight.normal)));

  static pw.Widget header(String title, String monthYear, String showroomName,
      pw.MemoryImage? logo, String timestamp) {
    return pw.Column(
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Row(
              children: [
                if (logo != null) ...[
                  pw.Container(
                    width: 50,
                    height: 50,
                    child: pw.Image(logo, fit: pw.BoxFit.contain),
                  ),
                  pw.SizedBox(width: 12),
                ],
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      safeText(showroomName.isNotEmpty
                          ? showroomName
                          : 'Showroom Pulse'),
                      style: pw.TextStyle(
                          fontSize: 20,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.cyan700),
                    ),
                    pw.Text(
                      safeText(title),
                      style: const pw.TextStyle(
                          fontSize: 10,
                          color: PdfColors.grey600,
                          letterSpacing: 1.2),
                    ),
                  ],
                ),
              ],
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  safeText(monthYear),
                  style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey800),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  safeText(timestamp),
                  style:
                      const pw.TextStyle(fontSize: 8, color: PdfColors.grey500),
                ),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Divider(thickness: 1.5, color: PdfColors.cyan700),
        pw.SizedBox(height: 10),
      ],
    );
  }

  static pw.Widget footer(pw.Context context) {
    return pw.Column(
      children: [
        pw.Divider(thickness: 0.5, color: PdfColors.grey400),
        pw.SizedBox(height: 4),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Showroom Pulse - Confidential',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey500),
            ),
            pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey500),
            ),
          ],
        ),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
