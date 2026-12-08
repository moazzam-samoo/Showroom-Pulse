import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:showroom_pdf/showroom_pdf.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/sp_tokens.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../data/local_wipe.dart';
import '../../data/models/pdf_document_spec.dart';

class PdfFileActions {
  const PdfFileActions({this.shareFile});

  final Future<void> Function(File, String)? shareFile;

  Future<Uri?> save(String name, Uint8List bytes) => FilePicker.saveFile(
      fileName: name, bytes: bytes, mimeType: 'application/pdf');

  Future<bool> open(Uri uri) async {
    if (uri.scheme == 'content') {
      return await const MethodChannel('showroompulse/device')
              .invokeMethod<bool>('openSavedPdf', {'uri': uri.toString()}) ??
          false;
    }
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> share(Directory cache, String name, Uint8List bytes) async {
    final generation = LocalWipe.generation;
    await cache.create(recursive: true);
    if (generation != LocalWipe.generation) return;
    final file =
        File('${cache.path}/${DateTime.now().microsecondsSinceEpoch}_$name');
    await file.writeAsBytes(bytes, flush: true);
    if (generation != LocalWipe.generation) {
      if (await file.exists()) await file.delete();
      return;
    }
    final send = shareFile;
    if (send != null) return send(file, name);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path, mimeType: 'application/pdf')],
      fileNameOverrides: [name],
    ));
  }
}

Future<Uint8List> buildMobilePdf(PdfDocumentSpec spec, Uint8List? logo) {
  if (spec.statement case final statement?) {
    return StatementPdf().build(statement,
        showroomName: spec.showroomName, logoBytes: logo, asOf: spec.asOfLabel);
  }
  if (spec.reportContent case final content?) {
    return DesktopReports.build(content,
        showroomName: spec.showroomName,
        period: spec.periodLabel,
        timestamp: spec.asOfLabel,
        logoBytes: logo);
  }
  PdfReportRow row(PdfLineItem item) =>
      PdfReportRow(item.label, item.value, detail: item.sublabel);
  return ReportPdfKit.build(PdfReportData(
    title: spec.title,
    period: spec.periodLabel,
    showroom: spec.showroomName,
    asOf: spec.asOfLabel,
    logo: logo,
    summary: spec.summaryRows.map(row).toList(),
    sections: [
      for (final section in spec.sections)
        PdfReportSection(section.heading, section.items.map(row).toList())
    ],
  ));
}

String mobilePdfFileName(PdfDocumentSpec spec, DateTime date) {
  final stem = spec.suggestedFileName
      .replaceFirst(RegExp(r'\.pdf$', caseSensitive: false), '')
      .replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_');
  final prefix =
      stem.startsWith('ShowroomPulse_') ? stem : 'ShowroomPulse_$stem';
  final day = date.toIso8601String().split('T').first;
  return '${prefix.length > 100 ? prefix.substring(0, 100) : prefix}_$day.pdf';
}

class LivePdfPreview extends StatefulWidget {
  const LivePdfPreview(
      {super.key,
      required this.spec,
      required this.cache,
      this.actions = const PdfFileActions(),
      this.previewBuilder});

  final PdfDocumentSpec spec;
  final Directory? cache;
  final PdfFileActions actions;
  final Widget Function(Uint8List)? previewBuilder;

  @override
  State<LivePdfPreview> createState() => _LivePdfPreviewState();
}

class _LivePdfPreviewState extends State<LivePdfPreview> {
  late Future<Uint8List> _bytes = _build();
  bool _busy = false;

  Future<Uint8List> _build() async {
    final logo = await rootBundle.load('assets/app_logo.jpeg');
    return buildMobilePdf(widget.spec,
        logo.buffer.asUint8List(logo.offsetInBytes, logo.lengthInBytes));
  }

  void _message(String text, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        action: action,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 80),
      ));
  }

  Future<void> _open(Uri uri) async {
    try {
      if (await widget.actions.open(uri)) return;
    } catch (_) {}
    _message('Could not open the saved PDF.');
  }

  Future<void> _export(Uint8List bytes, {required bool share}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final filename = mobilePdfFileName(widget.spec, DateTime.now());
    try {
      if (share) {
        final cache = widget.cache;
        if (cache == null) throw StateError('PDF cache unavailable');
        await widget.actions.share(cache, filename, bytes);
      } else {
        final uri = await widget.actions.save(filename, bytes);
        if (uri == null) {
          _message('Save cancelled. No file was written.');
        } else {
          _message('Saved: $filename',
              action:
                  SnackBarAction(label: 'Open', onPressed: () => _open(uri)));
        }
      }
    } catch (_) {
      _message(share ? 'Could not share the PDF.' : 'Could not save the PDF.',
          action: SnackBarAction(
              label: 'Retry', onPressed: () => _export(bytes, share: share)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: SpAppBar(
            title: 'PDF Preview',
            subtitle: widget.spec.branchName,
            showBack: true),
        body: FutureBuilder<Uint8List>(
            future: _bytes,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                    child: SpStateView.error(
                        title: 'Could not load the PDF',
                        message: 'Try generating the document again.',
                        onRetry: () => setState(() => _bytes = _build())));
              }
              final bytes = snapshot.data;
              if (bytes == null) {
                return const Center(child: CircularProgressIndicator());
              }
              return Column(children: [
                Expanded(
                    child: widget.previewBuilder?.call(bytes) ??
                        PdfPreview(
                            build: (_) => bytes,
                            useActions: false,
                            allowPrinting: false,
                            allowSharing: false,
                            canChangePageFormat: false,
                            canChangeOrientation: false,
                            canDebug: false)),
                SafeArea(
                    top: false,
                    child: Padding(
                        padding: const EdgeInsets.all(SpTokens.space16),
                        child: Row(children: [
                          Expanded(
                              child: SpSecondaryButton(
                                  label: 'Share',
                                  onPressed: _busy
                                      ? null
                                      : () => _export(bytes, share: true))),
                          const SizedBox(width: SpTokens.space12),
                          Expanded(
                              child: SpPrimaryButton(
                                  label: 'Save PDF',
                                  onPressed: _busy
                                      ? null
                                      : () => _export(bytes, share: false))),
                        ]))),
              ]);
            }),
      );
}
// Authored by: Moazzam Samoo
