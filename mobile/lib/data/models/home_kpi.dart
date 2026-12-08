enum HomeKpi {
  monthlySales('Monthly Sales'),
  availableCash('Available Cash'),
  unitsInStock('Units in Stock'),
  dueEmis('Due EMIs'),
  installmentValue('Installment Value'),
  totalProfit('Total Profit'),
  totalExpenses('Total Expenses'),
  maintenanceSpend('Maintenance Spend');

  const HomeKpi(this.label);

  final String label;

  static const defaults = [monthlySales, availableCash, unitsInStock, dueEmis];

  static List<HomeKpi> restore(List<String> names) {
    if (names.length != defaults.length ||
        names.toSet().length != defaults.length) {
      return defaults;
    }
    final byName = {for (final kpi in values) kpi.name: kpi};
    final result =
        names.map((name) => byName[name]).whereType<HomeKpi>().toList();
    return result.length == defaults.length ? result : defaults;
  }
}
// Authored by: Moazzam Samoo
