import 'package:showroom_pdf/showroom_pdf.dart';

enum PdfDocumentKind {
  reports,
  stock,
  contractStatement,
  customerStatement,
  investmentSummary,
}

class PdfLineItem {
  const PdfLineItem({
    required this.label,
    required this.value,
    this.sublabel,
  });

  final String label;
  final String value;
  final String? sublabel;
}

class PdfDocumentSpec {
  const PdfDocumentSpec({
    required this.kind,
    required this.title,
    required this.showroomName,
    required this.branchName,
    required this.periodLabel,
    required this.asOfLabel,
    required this.pageCount,
    required this.suggestedFileName,
    required this.summaryRows,
    required this.sections,
    this.statement,
    this.reportContent,
  });

  final PdfDocumentKind kind;
  final String title;
  final String showroomName;
  final String branchName;
  final String periodLabel;
  final String asOfLabel;
  final int pageCount;
  final String suggestedFileName;
  final List<PdfLineItem> summaryRows;
  final List<PdfSection> sections;
  final StatementPdfData? statement;
  final PdfReportContent? reportContent;
}

class PdfSection {
  const PdfSection({required this.heading, required this.items});

  final String heading;
  final List<PdfLineItem> items;
}
// Authored by: Moazzam Samoo
