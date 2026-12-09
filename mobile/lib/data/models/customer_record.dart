class CustomerRecord {
  const CustomerRecord({
    required this.uid,
    required this.branchId,
    required this.fullName,
    required this.initials,
    required this.maskedPhone,
    required this.maskedCnic,
    this.phone = '',
    this.dateRegistered,
    this.searchKeys = '',
  });

  final String uid;
  final String branchId;
  final String fullName;
  final String initials;
  final String maskedPhone;
  final String maskedCnic;

  /// The full phone number, for Call (M10).
  final String phone;
  final DateTime? dateRegistered;

  /// Lower-case name, phone digits and the CNIC's first 5 and last digit:
  /// search without keeping the full CNIC.
  final String searchKeys;
}
// Authored by: Moazzam Samoo
