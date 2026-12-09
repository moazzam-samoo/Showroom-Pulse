import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:license_admin/showroom_repository.dart';
import 'package:showroom_license/showroom_license.dart';

final _money = NumberFormat.decimalPattern('en_IN');

String formatRs(int amount) => 'Rs ${_money.format(amount)}';

String statusLabel(ShowroomStatus s) => switch (s) {
      ShowroomStatus.active => 'Active',
      ShowroomStatus.expiringSoon => 'Renewal due',
      ShowroomStatus.grace => 'Grace',
      ShowroomStatus.readOnly => 'Read-only',
      ShowroomStatus.disabled => 'Disabled',
    };

Color statusColor(ShowroomStatus s) => switch (s) {
      ShowroomStatus.active => const Color(0xFF16A34A),
      ShowroomStatus.expiringSoon => const Color(0xFFF59E0B),
      ShowroomStatus.grace => const Color(0xFFEF4444),
      ShowroomStatus.readOnly => const Color(0xFFB91C1C),
      ShowroomStatus.disabled => const Color(0xFF64748B),
    };

/// "10 days left", "Last day today", "Grace: 4 days left", "Read-only".
String daysText(ShowroomRepository repo, Showroom s) {
  final st = repo.statusOf(s);
  final d = repo.daysLeft(s);
  return switch (st) {
    ShowroomStatus.disabled => 'Disabled',
    ShowroomStatus.readOnly => 'Read-only since ${formatDisplayDate(s.validUntil.add(Duration(days: (s.trial ? 0 : LicensePolicy.graceDays) + 1)))}',
    ShowroomStatus.grace => 'Grace: ${LicensePolicy.graceDays + 1 + d} day${LicensePolicy.graceDays + 1 + d == 1 ? '' : 's'} left',
    _ => '${s.trial ? 'Trial: ' : ''}${d == 0 ? 'Last day today' : '$d day${d == 1 ? '' : 's'} left'}',
  };
}

String actionLabel(String action) =>
    action.isEmpty ? '' : '${action[0].toUpperCase()}${action.substring(1)}';

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final ShowroomStatus status;

  @override
  Widget build(BuildContext context) {
    final c = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(statusLabel(status),
          style: TextStyle(color: c, fontWeight: FontWeight.w600, fontSize: 12)),
    );
  }
}
// Authored by: Moazzam Samoo
