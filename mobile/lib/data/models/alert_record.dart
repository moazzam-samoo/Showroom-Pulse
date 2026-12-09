enum AlertKind { dueEmi, overdueEmi, systemSync, billing }

class AlertRecord {
  const AlertRecord({
    required this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.date,
    required this.isTodayGroup,
    this.amountPaisa,
    this.contractUid,
  });

  final String id;
  final AlertKind kind;
  final String title;
  final String subtitle;
  final DateTime date;
  final bool isTodayGroup;
  final int? amountPaisa;
  final String? contractUid;
}
// Authored by: Moazzam Samoo
