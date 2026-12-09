import 'package:tahir_showroom/app/core/services/sync_key_repair.dart';
import '../../features/sales/domain/sales_tax_service.dart';
import 'package:get/get.dart';
import '../services/file_service.dart';
import '../services/isar_service.dart';
import '../services/media_path_repair.dart';
import '../../features/inventory/domain/bike_data_repair.dart';
import '../../features/reports/domain/expense_service.dart';
import '../services/theme_service.dart';
import '../../features/auth/presentation/controllers/login_controller.dart';
import '../../features/auth/data/auth_service.dart';
import '../services/notification_service.dart';
import '../services/report_pdf_service.dart';
import '../../features/cloud/data/cloud_connection.dart';
import '../../features/cloud/domain/cloud_sync_service.dart';
import 'package:tahir_showroom/app/features/sync/domain/cloud_records.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/widgets/release_restore_dialog.dart';
import '../../features/cloud/domain/cloud_status_service.dart';
import '../../features/cloud/domain/workspace_status.dart';
import '../../features/cloud/domain/cloud_account.dart';
import '../../features/cloud/domain/cloud_approval_watcher.dart';
import '../../features/cloud/data/firebase_cloud.dart';
import '../../features/cloud/presentation/bindings/cloud_pane_binding.dart';
import '../../features/cloud/presentation/widgets/cloud_pane.dart';
import '../license/signed_license.dart';
import '../widgets/app_toast.dart';
import '../../features/sync/domain/publisher.dart';
import '../services/checkpoint_service.dart';
import '../services/update/update_service.dart';
import '../utils/app_shutdown.dart';
import '../../features/sales/presentation/controllers/new_sale_controller.dart';
import '../services/customer_export_service.dart';
import '../services/walkthrough_service.dart';
import '../../features/settings/data/repositories/settings_repository.dart';
import '../../features/settings/presentation/controllers/settings_controller.dart';/// InitialBinding - Registers all global services
class InitialBinding extends Bindings {
  @override
  void dependencies() {
    // Theme Service (immediately available)
    Get.put(ThemeService());
  }
}

/// Initialize async services
/// Call this in splash screen or app startup
Future<bool> initializeAsyncServices() async {
  // Initialize FileService first (creates directory structure)
  final fileService = await FileService().init();
  Get.put(fileService);
  
  // Initialize IsarService (database)
  final isarService = await IsarService().init();
  final receiptResetMarker = fileService.receiptSeriesResetMarker;
  if (await receiptResetMarker.exists()) {
    await SalesTaxService.rotateReceiptSeries(isarService.isar);
    await receiptResetMarker.delete();
  }
  Get.put(isarService);

  // R0.2: every synced row gets a uid and the main branch (fills only empty
  // fields, so it is safe on every start and after a restore).
  await SyncKeyRepair(isarService.isar).run();

  // Fix media paths saved by older versions (absolute paths, witness photos
  // that were never copied into the app folder).
  await MediaPathRepair(isarService.isar, fileService).run();
  await BikeDataRepair(isarService.isar).movePapersToDealerFields();
  // Connect expenses copied into the ledger by an old migration to their Expense rows
  await ExpenseService().linkLegacyExpenses();
  
  // Initialize Settings (depends on IsarService)
  final settingsRepo = SettingsRepository(isarService);
  Get.put(settingsRepo);
  final settingsController = SettingsController(settingsRepo);
  Get.put(settingsController, permanent: true);

  // Apply the saved theme, and save every later change (dashboard toggle or
  // Settings switch) to AppSettings.isDarkTheme.
  final themeService = Get.find<ThemeService>();
  themeService.applySaved(isDark: (await settingsRepo.getSettings()).isDarkTheme);
  themeService.onChanged = (isDark) async {
    final saved = await settingsRepo.getSettings();
    saved.isDarkTheme = isDark;
    await settingsRepo.updateSettings(saved);
    settingsController.settings.value?.isDarkTheme = isDark;
    settingsController.settings.refresh();
  };

  // Initialize CheckpointService (auto-snapshots)
  final checkpointService = CheckpointService(fileService, isarService);
  Get.put(checkpointService);
  await checkpointService.autoCheckpoint();
  
  // Initialize AuthService (authentication + session)
  final authService = await AuthService().init();
  Get.put(authService);
  
  // Initialize WalkthroughService
  final walkthroughService = await WalkthroughService().init();
  Get.put(walkthroughService);
  
  // Ensure default admin user exists
  bool isFreshDb = await authService.ensureDefaultUser();
  
  // Initialize NotificationService
  final notificationService = NotificationService();
  await notificationService.init();
  Get.put(notificationService, permanent: true);

  // Initialize ReportPdfService
  Get.put(ReportPdfService()); // Added ReportPdfService initialization
  
  // Initialize CustomerExportService (depends on FileService + ReportPdfService)
  Get.put(CustomerExportService());
  
  // Initial check and start timer
  await notificationService.checkAndNotify();
  notificationService.startPeriodicCheck();

  // Cloud sync (only does something once the showroom is online)
  final hold = Get.find<FileService>().cloudPublishHoldMarker;
  final cloudSync = Get.put(
      CloudSyncService(
        publish: (ws) => Publisher(Get.find<IsarService>().isar, CloudConnection.store(),
                workspace: ws, holdMarker: hold)
            .run(),
        releaseHold: () => Publisher.releaseHold(hold),
        // Publish on each change: a few seconds after the owner stops typing.
        changes: CloudRecords.changes(Get.find<IsarService>().isar),
      ),
      permanent: true);
  // Held after a restore or reset: the Dashboard asks once (if it is open
  // when the first sync finishes; otherwise it asks when it opens).
  ever<String?>(cloudSync.held, (reason) {
    if (reason != null && Get.currentRoute == '/dashboard') ReleaseRestoreDialog.maybePrompt();
  });
  cloudSync.syncNow();
  final cloudStatus = Get.put(
      CloudStatusService(
          read: CloudConnection.subscriptionReader(),
          readProof: CloudConnection.paymentProofs().read,
          workspaceStatus: WorkspaceStatus(CloudConnection.statusWriter())),
      permanent: true);
  cloudStatus.refresh();

  // Go Online: the approval (or rejection) is told by a Windows
  // notification, also when the wizard is closed; a waiting request is
  // checked in the background.
  CloudAccount.onDecision = (step, reason) {
    final approved = step != GoOnlineStep.rejected;
    final title = approved ? 'Cloud plan approved' : 'Cloud request not approved';
    final body = approved
        ? 'Open Settings → Cloud to upload your data and finish Go Online.'
        : (reason.isEmpty ? 'Open Settings → Cloud to see why.' : reason);
    Future<void> open() async {
      Get.find<SettingsController>().changeCategory('Cloud');
      if (Get.currentRoute != '/settings') await Get.offNamed('/settings');
      ensureCloudPane().show(CloudPage.goOnline);
    }

    notificationService.showMessage(title, body, onClick: open);
    if (approved) {
      AppToast.showSuccess(title: title, message: body);
    } else {
      AppToast.showError(title: title, message: body);
    }
  };
  final watcher = Get.put(
      CloudApprovalWatcher(
        check: () => CloudAccount(FirebaseCloudAuth(), CloudConnection.trialRequests(),
                pcId: SignedLicense.deviceId,
                branchId: Get.find<SettingsController>().settings.value?.mainBranchUid ?? '')
            .status(),
      ),
      permanent: true);
  watcher.tick();

  // Windows updater (plan §5, §12.8): checks at start and every 6 hours.
  final updates = Get.put(
      UpdateService(
        backup: (version) => Get.find<CheckpointService>().beforeUpdate(version),
        closeDatabase: AppShutdown.closeDatabaseChecked,
        busyReason: updateBusyReason,
      ),
      permanent: true);
  updates.start();

  return isFreshDb;
}

/// Why the app should not close for an update right now, or null.
String? updateBusyReason() {
  if (Get.isRegistered<NewSaleController>() && Get.find<NewSaleController>().isProcessingSale.value) {
    return 'Finish the current sale first.';
  }
  if (Get.isRegistered<SettingsController>()) {
    final s = Get.find<SettingsController>();
    if (s.isExporting.value || s.isImporting.value || s.isCompressingMedia.value) {
      return 'Wait for the backup or restore to finish first.';
    }
  }
  return null;
}

/// Register Login page dependencies
class LoginBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => LoginController());
  }
}

// Authored by: Moazzam Samoo
