import 'package:flutter/material.dart';

import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/widgets/sp_amount_text.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_bottom_sheet.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_list_row.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../core/widgets/sp_status_badge.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../data/models/pdf_document_spec.dart';
import '../../state/app_scenarios.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';
import 'live_pdf_preview.dart';

class PdfPreviewScreen extends StatelessWidget {
  const PdfPreviewScreen({
    super.key,
    required this.spec,
  });

  final PdfDocumentSpec spec;

  void _openSavePicker(BuildContext context, MockAppController controller) {
    SpBottomSheet.show<void>(
      context,
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.fromLTRB(
          SpTokens.space16,
          SpTokens.space16,
          SpTokens.space16,
          SpTokens.space16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Try Saving a PDF', style: SpTypography.headlineMd),
            const SizedBox(height: SpTokens.space4),
            Text(
              spec.suggestedFileName,
              style: SpTypography.labelSm.copyWith(color: SpColors.textSecondary),
            ),
            const SizedBox(height: SpTokens.space8),
            Text(
              'Choose a folder to try the save steps. This uses a sample document.',
              style: SpTypography.labelSm.copyWith(color: SpColors.textSecondary),
            ),
            const SizedBox(height: SpTokens.space12),
            const Divider(height: 1),
            SpListRow(
              leading: const Icon(
                Icons.folder_outlined,
                color: SpColors.navy,
              ),
              title: 'Downloads / ShowroomPulse',
              subtitle: 'Save sample PDF into phone Downloads',
              onTap: () {
                controller.saveMockPdf('Downloads / ShowroomPulse');
                Navigator.of(sheetCtx).pop();
              },
            ),
            SpListRow(
              leading: const Icon(
                Icons.description_outlined,
                color: SpColors.navy,
              ),
              title: 'Documents / Reports',
              subtitle: 'Save sample PDF into Documents',
              showDivider: false,
              onTap: () {
                controller.saveMockPdf('Documents / Reports');
                Navigator.of(sheetCtx).pop();
              },
            ),
            const SizedBox(height: SpTokens.space12),
            SpSecondaryButton(
              label: 'Cancel',
              onPressed: () {
                controller.cancelMockPdfSave();
                Navigator.of(sheetCtx).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openShareSheet(BuildContext context) {
    SpBottomSheet.show<void>(
      context,
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.fromLTRB(
          SpTokens.space16,
          SpTokens.space16,
          SpTokens.space16,
          SpTokens.space16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Try Sharing a PDF', style: SpTypography.headlineMd),
            const SizedBox(height: SpTokens.space4),
            Text(
              spec.suggestedFileName,
              style: SpTypography.labelSm.copyWith(color: SpColors.textSecondary),
            ),
            const SizedBox(height: SpTokens.space8),
            Text(
              'Choose an option to see how sharing works with a sample document.',
              style: SpTypography.labelSm.copyWith(color: SpColors.textSecondary),
            ),
            const SizedBox(height: SpTokens.space12),
            const Divider(height: 1),
            for (final target in const [
              ('WhatsApp', Icons.chat_bubble_outline_rounded),
              ('Email', Icons.mail_outline_rounded),
              ('Copy Link', Icons.link_rounded),
            ])
              SpListRow(
                leading: Icon(target.$2, color: SpColors.navy),
                title: target.$1,
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(
                          'Sharing example complete: ${target.$1}.',
                        ),
                      ),
                    );
                },
              ),
            const SizedBox(height: SpTokens.space12),
            SpSecondaryButton(
              label: 'Close',
              onPressed: () => Navigator.of(sheetCtx).pop(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppStateScope.of(context);
    final sync = controller.syncScenario;
    final isDeleted = controller.isOnlineCopyDeleted;
    // Plan §B rows 4–6: blocked only when there is no saved copy.
    final isBlocked = !controller.showsCachedData || isDeleted;
    if (!isBlocked && controller.ownerSource != null && !controller.isDemo) {
      return LivePdfPreview(spec: spec, cache: controller.pdfDir);
    }

    return Scaffold(
      appBar: SpAppBar(
        title: 'PDF Preview',
        subtitle:
            '${spec.branchName} · ${spec.pageCount} ${spec.pageCount == 1 ? 'page' : 'pages'}',
        showBack: true,
      ),
      body: isBlocked
          ? _buildBlocked(controller, sync, isDeleted)
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(SpTokens.space16),
                    children: [
                      if (controller.isDemo) ...[
                        const SpStatusBanner(
                          tone: SpBannerTone.info,
                          icon: Icons.info_outline_rounded,
                          message:
                              'You can view this sample PDF here. Pair this phone to see the save and share options.',
                        ),
                        const SizedBox(height: SpTokens.space12),
                      ] else if (controller.pdfSaveState ==
                          MockPdfSaveState.saved) ...[
                        SpStatusBanner(
                          tone: SpBannerTone.warning,
                          icon: Icons.check_circle_outline_rounded,
                          message:
                              'Save example complete. Your chosen folder was ${controller.lastSavedPdfLocation ?? 'Downloads'}.',
                        ),
                        const SizedBox(height: SpTokens.space12),
                      ] else if (controller.pdfSaveState ==
                          MockPdfSaveState.cancelled) ...[
                        const SpStatusBanner(
                          tone: SpBannerTone.info,
                          icon: Icons.info_outline_rounded,
                          message:
                              'Save cancelled.',
                        ),
                        const SizedBox(height: SpTokens.space12),
                      ] else if (controller.pdfSaveState ==
                          MockPdfSaveState.failed) ...[
                        SpStatusBanner(
                          tone: SpBannerTone.error,
                          icon: Icons.error_outline_rounded,
                          message:
                              'The example could not save. Tap Try again.',
                          actionLabel: 'Retry',
                          onAction: () => _openSavePicker(context, controller),
                        ),
                        const SizedBox(height: SpTokens.space12),
                      ],
                      Container(
                        padding: const EdgeInsets.all(SpTokens.space16),
                        decoration: BoxDecoration(
                          color: SpColors.white,
                          borderRadius:
                              BorderRadius.circular(SpTokens.radiusCard),
                          border: Border.all(color: SpColors.borderSubtle),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x0D0F172A),
                              blurRadius: 10,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Wrap(
                              spacing: SpTokens.space8,
                              runSpacing: SpTokens.space8,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  spec.showroomName,
                                  style: SpTypography.headlineMd,
                                ),
                                SpStatusBadge(label: spec.branchName),
                              ],
                            ),
                            const SizedBox(height: SpTokens.space8),
                            Text(spec.title, style: SpTypography.labelLg),
                            const SizedBox(height: SpTokens.space4),
                            Text(
                              spec.periodLabel,
                              style: SpTypography.bodyMd.copyWith(
                                color: SpColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: SpTokens.space8),
                            Wrap(
                              spacing: SpTokens.space8,
                              runSpacing: SpTokens.space8,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  spec.asOfLabel,
                                  style: SpTypography.tabular(
                                    SpTypography.labelSm,
                                  ),
                                ),
                                SpStatusBadge(
                                  label: 'Page 1 of ${spec.pageCount}',
                                  emphasized: true,
                                ),
                              ],
                            ),
                            if (spec.summaryRows.isNotEmpty) ...[
                              const SizedBox(height: SpTokens.space12),
                              Container(
                                padding: const EdgeInsets.all(SpTokens.space12),
                                decoration: BoxDecoration(
                                  color: SpColors.surfaceCard,
                                  borderRadius: BorderRadius.circular(
                                    SpTokens.radiusControl,
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    for (var i = 0;
                                        i < spec.summaryRows.length;
                                        i++) ...[
                                      if (i > 0)
                                        const SizedBox(height: SpTokens.space8),
                                      _PdfSummaryRow(item: spec.summaryRows[i]),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                            for (final section in spec.sections) ...[
                              const SizedBox(height: SpTokens.space16),
                              Text(
                                section.heading,
                                style: SpTypography.bodyStrong,
                              ),
                              const SizedBox(height: SpTokens.space8),
                              const Divider(height: 1),
                              for (final item in section.items)
                                _PdfLineRow(item: item),
                            ],
                            const SizedBox(height: SpTokens.space16),
                            Text(
                              'Sample document · ${spec.suggestedFileName}',
                              style: SpTypography.labelSm.copyWith(
                                color: SpColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(SpTokens.space16),
                  decoration: const BoxDecoration(
                    color: SpColors.white,
                    border: Border(
                      top: BorderSide(color: SpColors.borderSubtle),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      children: [
                        Expanded(
                          child: SpSecondaryButton(
                            label: 'Share',
                            icon: Icons.share_outlined,
                            onPressed: controller.isDemo
                                ? null
                                : () => _openShareSheet(context),
                          ),
                        ),
                        const SizedBox(width: SpTokens.space12),
                        Expanded(
                          child: SpPrimaryButton(
                            label: 'Save PDF',
                            icon: Icons.download_outlined,
                            onPressed: controller.isDemo
                                ? null
                                : () => _openSavePicker(context, controller),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildBlocked(
    MockAppController controller,
    SyncScenario sync,
    bool isDeleted,
  ) {
    if (sync == SyncScenario.loading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: SpStateView.loading(message: 'Preparing PDF preview...'),
        ),
      );
    }
    if (isDeleted) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: SpStateView.empty(
            icon: Icons.cloud_off_rounded,
            title: 'PDF preview unavailable',
            message:
                'This online copy was deleted. Go Online again on your Windows PC to regenerate previews.',
          ),
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(SpTokens.space16),
        child: SpStateView.error(
          title: 'PDF preview unavailable',
          message:
              'Connect to the internet at least once to preview or save branch documents.',
          onRetry: controller.pullToRefresh,
        ),
      ),
    );
  }
}

class _PdfSummaryRow extends StatelessWidget {
  const _PdfSummaryRow({required this.item});

  final PdfLineItem item;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(
          flex: 1,
          fit: FlexFit.loose,
          child: Text(
            item.label,
            style: SpTypography.labelSm.copyWith(color: SpColors.textSecondary),
          ),
        ),
        const SizedBox(width: SpTokens.space12),
        Expanded(
          flex: 1,
          child: Text(
            item.value,
            textAlign: TextAlign.end,
            style: SpTypography.tabular(SpTypography.bodyStrong),
          ),
        ),
      ],
    );
  }
}

class _PdfLineRow extends StatelessWidget {
  const _PdfLineRow({required this.item});

  final PdfLineItem item;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: SpTokens.space8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.label, style: SpTypography.bodyMd),
                    if (item.sublabel != null &&
                        item.sublabel!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        item.sublabel!,
                        style: SpTypography.tabular(SpTypography.labelSm),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: SpTokens.space12),
              SpAmountText(
                item.value,
                style: SpTypography.bodyStrong,
              ),
            ],
          ),
        ),
        const Divider(height: 1),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
