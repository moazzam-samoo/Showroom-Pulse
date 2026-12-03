/// Lifecycle of an installment contract. Stored by the app's database, so
/// never reorder or remove values.
enum ContractStatusEnum {
  active,
  partiallyPaid,
  overdue,
  completed,
  defaulted,
}

/// How the markup on an installment sale is given. Stored; never reorder.
enum MarkupType {
  percentage, // % of the cash price
  fixed, // fixed amount
}
// Authored by: Moazzam Samoo
