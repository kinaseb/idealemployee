class Employee {
  final int? id;
  final String firstName;
  final String lastName;
  final String? photoPath;
  final double baseSalary;
  final DateTime hireDate;
  final List<int> weekendDays; // 1=Mon, ..., 7=Sun
  final bool isActive;

  // New Fields
  final String? phone1;
  final String? phone2;
  final String? address;
  final DateTime? birthDate;
  final String? birthPlace;
  final String? nin; // National ID Number
  final String? ssn; // Social Security Number
  final String? bloodGroup;
  final String? educationLevel;
  final String? emergencyPhone;
  final String? emergencyContactName;
  final String? terminationReason;
  final double initialLeaveBalance; // New field for manual leave balance
  final double manualLeaveTaken; // New field for manual leave taken
  final String? position; // New field

  Employee({
    this.id,
    required this.firstName,
    required this.lastName,
    this.photoPath,
    required this.baseSalary,
    required this.hireDate,
    required this.weekendDays,
    this.isActive = true,
    this.phone1,
    this.phone2,
    this.address,
    this.birthDate,
    this.birthPlace,
    this.nin,
    this.ssn,
    this.bloodGroup,
    this.educationLevel,
    this.emergencyPhone,
    this.emergencyContactName,
    this.terminationReason,
    this.initialLeaveBalance = 0.0,
    this.manualLeaveTaken = 0.0,
    this.position,
  });

  int? get age {
    if (birthDate == null) return null;
    final now = DateTime.now();
    int age = now.year - birthDate!.year;
    if (now.month < birthDate!.month ||
        (now.month == birthDate!.month && now.day < birthDate!.day)) {
      age--;
    }
    return age;
  }

  // Méthode pour créer une copie modifiée de l'employé
  Employee copyWith({
    int? id,
    String? firstName,
    String? lastName,
    String? photoPath,
    double? baseSalary,
    DateTime? hireDate,
    List<int>? weekendDays,
    bool? isActive,
    String? phone1,
    String? phone2,
    String? address,
    DateTime? birthDate,
    String? birthPlace,
    String? nin,
    String? ssn,
    String? bloodGroup,
    String? educationLevel,
    String? emergencyPhone,
    String? emergencyContactName,
    String? terminationReason,
    double? initialLeaveBalance,
    double? manualLeaveTaken,
    String? position,
  }) {
    return Employee(
      id: id ?? this.id,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      photoPath: photoPath ?? this.photoPath,
      baseSalary: baseSalary ?? this.baseSalary,
      hireDate: hireDate ?? this.hireDate,
      weekendDays: weekendDays ?? this.weekendDays,
      isActive: isActive ?? this.isActive,
      phone1: phone1 ?? this.phone1,
      phone2: phone2 ?? this.phone2,
      address: address ?? this.address,
      birthDate: birthDate ?? this.birthDate,
      birthPlace: birthPlace ?? this.birthPlace,
      nin: nin ?? this.nin,
      ssn: ssn ?? this.ssn,
      bloodGroup: bloodGroup ?? this.bloodGroup,
      educationLevel: educationLevel ?? this.educationLevel,
      emergencyPhone: emergencyPhone ?? this.emergencyPhone,
      emergencyContactName: emergencyContactName ?? this.emergencyContactName,
      terminationReason: terminationReason ?? this.terminationReason,
      initialLeaveBalance: initialLeaveBalance ?? this.initialLeaveBalance,
      manualLeaveTaken: manualLeaveTaken ?? this.manualLeaveTaken,
      position: position ?? this.position,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'firstName': firstName,
      'lastName': lastName,
      'photoPath': photoPath,
      'baseSalary': baseSalary,
      'hireDate': hireDate.toIso8601String(),
      'weekendDays': weekendDays.join(','),
      'isActive': isActive ? 1 : 0,
      'phone1': phone1,
      'phone2': phone2,
      'address': address,
      'birthDate': birthDate?.toIso8601String(),
      'birthPlace': birthPlace,
      'nin': nin,
      'ssn': ssn,
      'bloodGroup': bloodGroup,
      'educationLevel': educationLevel,
      'emergencyPhone': emergencyPhone,
      'emergencyContactName': emergencyContactName,
      'terminationReason': terminationReason,
      'initialLeaveBalance': initialLeaveBalance,
      'manualLeaveTaken': manualLeaveTaken,
      'position': position,
    };
  }

  factory Employee.fromMap(Map<String, dynamic> map) {
    return Employee(
      id: map['id'],
      firstName: map['firstName'],
      lastName: map['lastName'],
      photoPath: map['photoPath'],
      baseSalary: map['baseSalary'],
      hireDate: DateTime.parse(map['hireDate']),
      weekendDays: (map['weekendDays'] as String)
          .split(',')
          .map((e) => int.parse(e))
          .toList(),
      isActive: map['isActive'] == 1,
      phone1: map['phone1'],
      phone2: map['phone2'],
      address: map['address'],
      birthDate: map['birthDate'] != null
          ? DateTime.parse(map['birthDate'])
          : null,
      birthPlace: map['birthPlace'],
      nin: map['nin'],
      ssn: map['ssn'],
      bloodGroup: map['bloodGroup'],
      educationLevel: map['educationLevel'],
      emergencyPhone: map['emergencyPhone'],
      emergencyContactName: map['emergencyContactName'],
      terminationReason: map['terminationReason'],
      initialLeaveBalance: map['initialLeaveBalance'] ?? 0.0,
      manualLeaveTaken: map['manualLeaveTaken'] ?? 0.0,
      position: map['position'],
    );
  }
}
