import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/features/installments/contract_detail_screen.dart';
import 'package:showroom_pulse_mobile/features/installments/installments_screen.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets(
      '27 Installments displays computed filters, excludes Collect, preserves filter across Detail, and respects offlineNoCache',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 884);
    addTearDown(tester.view.reset);

    final controller = MockAppController()..startOwnerSession();
    final ds = controller.currentWorkspace.dataset;

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.shell,
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Installment Value'));
    await tester.pumpAndSettle();

    expect(find.byType(InstallmentsScreen), findsOneWidget);
    expect(
      find.text('${ds.branchName} · ${ds.dueTodayAndOverdueCount} EMIs due'),
      findsOneWidget,
    );

    final todayLabel = 'Today (${ds.contractsDueToday.length})';
    final overdueLabel = 'Overdue (${ds.contractsOverdue.length})';
    final weekLabel = 'This Week (${ds.contractsDueThisWeek.length})';
    final allLabel = 'All (${ds.activeContracts.length})';

    expect(find.text(todayLabel), findsOneWidget);
    expect(find.text(overdueLabel), findsOneWidget);
    expect(find.text(weekLabel), findsOneWidget);
    expect(find.text(allLabel), findsOneWidget);

    // Excludes R3 Collect action
    expect(find.text('Collect'), findsNothing);
    expect(find.textContaining('Collect Payment'), findsNothing);

    // Switch across filters
    await tester.tap(find.text(overdueLabel));
    await tester.pump();
    expect(
      controller.currentWorkspace.installmentFilter,
      InstallmentFilter.overdue,
    );

    await tester.ensureVisible(find.text(weekLabel));
    await tester.tap(find.text(weekLabel));
    await tester.pump();
    expect(
      controller.currentWorkspace.installmentFilter,
      InstallmentFilter.thisWeek,
    );

    await tester.ensureVisible(find.text(allLabel));
    await tester.tap(find.text(allLabel));
    await tester.pump();
    expect(
      controller.currentWorkspace.installmentFilter,
      InstallmentFilter.all,
    );

    // Tap Ali Demo -> opens Contract Detail (#SP-409), Back keeps All filter
    await tester.tap(find.text('Ali Demo').first);
    await tester.pumpAndSettle();
    expect(find.byType(ContractDetailScreen), findsOneWidget);
    expect(find.text('Contract #SP-409'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(InstallmentsScreen), findsOneWidget);
    expect(
      controller.currentWorkspace.installmentFilter,
      InstallmentFilter.all,
    );

    // Offline with no cache hides all Rs figures
    controller.setSyncScenario(SyncScenario.offlineNoCache);
    await tester.pump();
    expect(find.textContaining('Rs '), findsNothing);
  });

  testWidgets(
      '27 Installments handles 360dp width and 1.4x text scale without overflow',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    final controller = MockAppController()..startOwnerSession();
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(1.4),
          disableAnimations: true,
        ),
        child: ShowroomPulseApp(
          controller: controller,
          initialRoute: SpRoutes.shell,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Installment Value'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
// Authored by: Moazzam Samoo
