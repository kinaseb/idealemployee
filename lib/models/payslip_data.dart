class PayslipData {
  final DateTime period;
  final double baseSalary;
  final double dailyRate;
  final double hourlyRate;
  final int workedDays;

  final List<PayslipLine> earnings;
  final List<PayslipLine> deductions;

  final double grossSalary;
  final double totalDeductions;
  final double netSalary;

  PayslipData({
    required this.period,
    required this.baseSalary,
    required this.dailyRate,
    required this.hourlyRate,
    required this.workedDays,
    required this.earnings,
    required this.deductions,
    required this.grossSalary,
    required this.totalDeductions,
    required this.netSalary,
  });
}

class PayslipLine {
  final String label;
  final double? value; // e.g. number of hours/days
  final double? rate; // e.g. hourly rate
  final double amount; // Total amount for this line

  PayslipLine({
    required this.label,
    this.value,
    this.rate,
    required this.amount,
  });
}
