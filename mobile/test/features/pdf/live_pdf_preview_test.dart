import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/data/models/pdf_document_spec.dart';
import 'package:showroom_pulse_mobile/features/pdf/live_pdf_preview.dart';

const spec = PdfDocumentSpec(
    kind: PdfDocumentKind.reports,
    title: 'Sales Tax',
    showroomName: 'River Motors',
    branchName: 'Main Branch',
    periodLabel: 'December 2026',
    asOfLabel: 'As of 08 Dec',
    pageCount: 1,
    suggestedFileName: 'ShowroomPulse_Report.pdf',
    summaryRows: [PdfLineItem(label: 'Collections', value: 'Rs 1,000')],
    sections: []);

class RecordingActions extends PdfFileActions {
  RecordingActions({super.shareFile});
  String? savedName;
  Uint8List? savedBytes;
  Uri? saveResult;
  Uri? opened;
  bool failSave = false;

  @override
  Future<Uri?> save(String name, Uint8List bytes) async {
    savedName = name;
    savedBytes = bytes;
    if (failSave) throw const FileSystemException('save failed');
    return saveResult;
  }

  @override
  Future<bool> open(Uri uri) async {
    opened = uri;
    return true;
  }
}

bool isPdf(Uint8List bytes) => String.fromCharCodes(bytes.take(4)) == '%PDF';

void main() {
  Future<void> show(WidgetTester tester, RecordingActions actions,
      {Directory? cache}) async {
    await tester.pumpWidget(MaterialApp(
        home: LivePdfPreview(
      spec: spec,
      cache: cache,
      actions: actions,
      previewBuilder: (bytes) =>
          Text(isPdf(bytes) ? 'Rendered PDF' : 'Unexpected bytes'),
    )));
    await tester.runAsync(() async {
      for (var i = 0;
          i < 20 && find.text('Rendered PDF').evaluate().isEmpty;
          i++) {
        await tester.pump(const Duration(milliseconds: 25));
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
    });
    expect(find.text('Rendered PDF'), findsOneWidget);
  }

  testWidgets(
      'Save passes the generated PDF and filename and Open gets the returned URI',
      (tester) async {
    final uri = Uri.parse('content://test/doc/report');
    final actions = RecordingActions()..saveResult = uri;
    await show(tester, actions);
    await tester.tap(find.text('Save PDF'));
    await tester.pumpAndSettle();
    expect(actions.savedName,
        matches(r'^ShowroomPulse_Report_\d{4}-\d{2}-\d{2}\.pdf$'));
    expect(isPdf(actions.savedBytes!), isTrue);
    expect(find.text('Saved: ${actions.savedName}'), findsOneWidget);
    await tester.tap(find.text('Open'));
    expect(actions.opened, uri);
  });

  testWidgets('cancel and write failure show status and Retry can save',
      (tester) async {
    final actions = RecordingActions();
    await show(tester, actions);
    await tester.tap(find.text('Save PDF'));
    await tester.pumpAndSettle();
    expect(find.text('Save cancelled. No file was written.'), findsOneWidget);

    actions.failSave = true;
    await tester.tap(find.text('Save PDF'));
    await tester.pumpAndSettle();
    expect(find.text('Could not save the PDF.'), findsOneWidget);

    actions.failSave = false;
    actions.saveResult = Uri.parse('content://test/doc/retry');
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Saved: ${actions.savedName}'), findsOneWidget);
  });

  testWidgets(
      'Share writes a PDF in the private cache and calls the native share seam',
      (tester) async {
    final cache = Directory.systemTemp.createTempSync('showroom-pdf-share');
    addTearDown(() => cache.deleteSync(recursive: true));
    File? shared;
    final actions = RecordingActions(shareFile: (file, name) async {
      expect(file.parent.path, cache.path);
      expect(file.path, endsWith(name));
      expect(isPdf(file.readAsBytesSync()), isTrue);
      shared = file;
    });
    await show(tester, actions, cache: cache);
    await tester.runAsync(() async {
      await tester.tap(find.text('Share'));
      for (var i = 0; i < 20 && shared == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
    });
    expect(shared, isNotNull);
    expect(actions.savedName, isNull);
  });
}
// Authored by: Moazzam Samoo
