class SalaryHistory {
  final int? id;
  final int employeeId;
  final double oldSalary;
  final double newSalary;
  final DateTime changeDate;
  final String? reason;

  SalaryHistory({
    this.id,
    required this.employeeId,
    required this.oldSalary,
    required this.newSalary,
    required this.changeDate,
    this.reason,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'employeeId': employeeId,
      'oldSalary': oldSalary,
      'newSalary': newSalary,
      'changeDate': changeDate.toIso8601String(),
      'reason': reason,
    };
  }

  factory SalaryHistory.fromMap(Map<String, dynamic> map) {
    return SalaryHistory(
      id: map['id'],
      employeeId: map['employeeId'],
      oldSalary: map['oldSalary'],
      newSalary: map['newSalary'],
      changeDate: DateTime.parse(map['changeDate']),
      reason: map['reason'],
    );
  }
}
