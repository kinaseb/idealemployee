class LeaveRequest {
  final int? id;
  final int employeeId;
  final DateTime startDate;
  final DateTime endDate;
  final String type; // 'Annual', 'Sick', 'Unpaid', etc.
  final String status; // 'Pending', 'Approved', 'Rejected'
  final bool isPaid;
  final String? comment;

  LeaveRequest({
    this.id,
    required this.employeeId,
    required this.startDate,
    required this.endDate,
    required this.type,
    this.status = 'Pending',
    this.isPaid = true,
    this.comment,
  });

  int get durationInDays {
    return endDate.difference(startDate).inDays + 1;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'employeeId': employeeId,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'type': type,
      'status': status,
      'isPaid': isPaid ? 1 : 0,
      'comment': comment,
    };
  }

  factory LeaveRequest.fromMap(Map<String, dynamic> map) {
    return LeaveRequest(
      id: map['id'],
      employeeId: map['employeeId'],
      startDate: DateTime.parse(map['startDate']),
      endDate: DateTime.parse(map['endDate']),
      type: map['type'],
      status: map['status'],
      isPaid: map['isPaid'] == 1,
      comment: map['comment'],
    );
  }
}
