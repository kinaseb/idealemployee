class LeaveRequest {
  final int? id;
  final int employeeId;
  final DateTime startDate;
  final DateTime endDate;
  final String type; // 'Annual', 'Sick', 'Unpaid', etc.
  final String status; // 'Pending', 'Approved', 'Rejected'
  final bool isPaid;
  final String? comment;
  final String requestType;
  final int? linkedEntityId;
  final double valueAmount;

  LeaveRequest({
    this.id,
    required this.employeeId,
    required this.startDate,
    required this.endDate,
    required this.type,
    this.status = 'Pending',
    this.isPaid = true,
    this.comment,
    this.requestType = 'Standard',
    this.linkedEntityId,
    this.valueAmount = 0.0,
  });

  int get durationInDays {
    return getWorkingDays(startDate, endDate);
  }

  static int getWorkingDays(DateTime start, DateTime end) {
    int days = 0;
    DateTime current = start;
    while (current.isBefore(end) || current.isAtSameMomentAs(end)) {
      // 6 = Saturday, 7 = Sunday
      if (current.weekday != DateTime.saturday &&
          current.weekday != DateTime.sunday) {
        days++;
      }
      current = current.add(const Duration(days: 1));
    }
    return days;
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
      'requestType': requestType,
      'linkedEntityId': linkedEntityId,
      'valueAmount': valueAmount,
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
      requestType: map['requestType'] ?? 'Standard',
      linkedEntityId: map['linkedEntityId'],
      valueAmount: map['valueAmount'] ?? 0.0,
    );
  }
}
