enum EventType {
  absence,
  retard,
  heureSup,
  jourSup,
  acompte,
  pret,
  remboursement,
  conge,
  pont,
  modificationSolde,
  paiementConge,
  absenceRegularisee,
  remboursementParConge,
}

class Event {
  final int? id;
  final int employeeId;
  final EventType type;
  final DateTime date;
  final double value; // Can be amount, hours, or days depending on type
  final String? comment;

  Event({
    this.id,
    required this.employeeId,
    required this.type,
    required this.date,
    required this.value,
    this.comment,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'employeeId': employeeId,
      'type': type.index, // Store enum index
      'date': date.toIso8601String(),
      'value': value,
      'comment': comment,
    };
  }

  factory Event.fromMap(Map<String, dynamic> map) {
    return Event(
      id: map['id'],
      employeeId: map['employeeId'],
      type: EventType.values[map['type']],
      date: DateTime.parse(map['date']),
      value: map['value'],
      comment: map['comment'],
    );
  }
}
