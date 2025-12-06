class Loan {
  final int? id;
  final int employeeId;
  final double totalAmount;
  final double monthlyAmount;
  final DateTime startDate;
  final bool isActive;
  final String? reason;

  Loan({
    this.id,
    required this.employeeId,
    required this.totalAmount,
    required this.monthlyAmount,
    required this.startDate,
    this.isActive = true,
    this.reason,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'employeeId': employeeId,
      'totalAmount': totalAmount,
      'monthlyAmount': monthlyAmount,
      'startDate': startDate.toIso8601String(),
      'isActive': isActive ? 1 : 0,
      'reason': reason,
    };
  }

  factory Loan.fromMap(Map<String, dynamic> map) {
    return Loan(
      id: map['id'],
      employeeId: map['employeeId'],
      totalAmount: map['totalAmount'],
      monthlyAmount: map['monthlyAmount'],
      startDate: DateTime.parse(map['startDate']),
      isActive: map['isActive'] == 1,
      reason: map['reason'],
    );
  }
}
