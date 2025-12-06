import 'dart:math';
import '../database/database_helper.dart';
import '../models/employee.dart';
import '../models/event.dart';

class Seeder {
  static final Random _random = Random();

  static Future<void> seed() async {
    final db = DatabaseHelper.instance;

    // 1. Clear existing data (optional, but good for clean state if requested,
    // but user said "remplis" (fill), maybe append?
    // Let's assume we append, but 20 new ones.
    // Actually, for a clean test, it might be better to verify if empty or just add.
    // I will just add them.)

    // 2. Generate Employees
    // 11 Active, 7 Inactive, 2 On Leave (Active + Leave Event)

    // Active Employees (11)
    for (int i = 0; i < 11; i++) {
      await _createEmployee(db, isActive: true, isOnLeave: false, index: i);
    }

    // Inactive Employees (7)
    for (int i = 0; i < 7; i++) {
      await _createEmployee(
        db,
        isActive: false,
        isOnLeave: false,
        index: i + 11,
      );
    }

    // On Leave Employees (2)
    for (int i = 0; i < 2; i++) {
      await _createEmployee(db, isActive: true, isOnLeave: true, index: i + 18);
    }
  }

  static Future<void> _createEmployee(
    DatabaseHelper db, {
    required bool isActive,
    required bool isOnLeave,
    required int index,
  }) async {
    final firstNames = [
      'Mohamed',
      'Amine',
      'Yassine',
      'Karim',
      'Sarah',
      'Leila',
      'Nadia',
      'Omar',
      'Khaled',
      'Fatima',
      'Ahmed',
      'Bilal',
      'Houda',
      'Samia',
      'Riad',
      'Mehdi',
      'Manel',
      'Imane',
      'Sofiane',
      'Walid',
    ];
    final lastNames = [
      'Benali',
      'Saidi',
      'Djerbal',
      'Mokhtari',
      'Belkacem',
      'Haddad',
      'Brahimi',
      'Mansouri',
      'Toumi',
      'Zerrouki',
      'Bouzid',
      'Hamdi',
      'Ait',
      'Khelil',
      'Dahmani',
      'Meziane',
      'Charef',
      'Guellal',
      'Abdi',
      'Sifi',
    ];
    final positions = [
      'Développeur',
      'Designer',
      'Comptable',
      'RH',
      'Commercial',
      'Chauffeur',
      'Agent de Sécurité',
      'Manager',
    ];

    final firstName = firstNames[index % firstNames.length];
    final lastName = lastNames[index % lastNames.length];
    final position = positions[_random.nextInt(positions.length)];

    final hireDate = DateTime.now().subtract(
      Duration(days: _random.nextInt(365 * 5)),
    );
    final baseSalary = 30000 + _random.nextInt(70000).toDouble();

    final employee = Employee(
      firstName: firstName,
      lastName: lastName,
      position: position,
      hireDate: hireDate,
      birthDate: DateTime(
        1980 + _random.nextInt(20),
        1 + _random.nextInt(12),
        1 + _random.nextInt(28),
      ),
      birthPlace: 'Alger',
      address: 'Cité $_random.nextInt(1000) Logements, Alger',
      phone1: '05${_random.nextInt(99999999).toString().padLeft(8, '0')}',
      baseSalary: baseSalary,
      isActive: isActive,
      weekendDays: [5, 6], // Vendredi, Samedi
    );

    final id = await db.addEmployee(employee.toMap());

    // Add Events based on status
    if (isOnLeave) {
      // Add a current leave
      final now = DateTime.now();
      await db.addLeaveRequest({
        'employeeId': id,
        'startDate': now.subtract(const Duration(days: 2)).toIso8601String(),
        'endDate': now.add(const Duration(days: 5)).toIso8601String(),
        'type': 'Congé Annuel',
        'comment': 'Vacances',
        'status': 'Approved',
        'isPaid': 1,
      });

      // Also add the event for the dashboard to pick it up
      for (int i = -2; i <= 5; i++) {
        await db.addEvent({
          'employeeId': id,
          'type': EventType.conge.index,
          'date': now.add(Duration(days: i)).toIso8601String(),
          'value': 1.0,
          'comment': 'Congé Annuel',
        });
      }
    }

    // Add random history for everyone
    if (isActive || _random.nextBool()) {
      // Even inactive might have history
      _addRandomEvents(db, id);
    }

    // Add Loans/Advances for some active employees
    if (isActive && _random.nextDouble() > 0.7) {
      await db.addLoan({
        'employeeId': id,
        'totalAmount': 50000.0 + _random.nextInt(100000),
        'monthlyAmount': 5000.0 + _random.nextInt(10000),
        'startDate': DateTime.now()
            .subtract(Duration(days: _random.nextInt(100)))
            .toIso8601String(),
        'isActive': 1,
        'reason': 'Achat Véhicule',
      });
    }
  }

  static Future<void> _addRandomEvents(DatabaseHelper db, int empId) async {
    final now = DateTime.now();
    for (int i = 0; i < 5; i++) {
      if (_random.nextDouble() > 0.6) continue;

      final date = now.subtract(Duration(days: _random.nextInt(60)));
      final typeRoll = _random.nextDouble();

      if (typeRoll < 0.3) {
        // Retard
        await db.addEvent({
          'employeeId': empId,
          'type': EventType.retard.index,
          'date': date.toIso8601String(),
          'value': 15.0 + _random.nextInt(45),
          'comment': 'Embouteillage',
        });
      } else if (typeRoll < 0.5) {
        // Absence / Maladie
        await db.addEvent({
          'employeeId': empId,
          'type': EventType.absence.index,
          'date': date.toIso8601String(),
          'value': 1.0,
          'comment': _random.nextBool() ? 'Maladie' : 'Absence injustifiée',
        });
      } else if (typeRoll < 0.7) {
        // Heure Sup
        await db.addEvent({
          'employeeId': empId,
          'type': EventType.heureSup.index,
          'date': date.toIso8601String(),
          'value': 1.0 + _random.nextInt(3),
          'comment': 'Projet urgent',
        });
      } else if (typeRoll < 0.8) {
        // Acompte
        await db.addEvent({
          'employeeId': empId,
          'type': EventType.acompte.index,
          'date': date.toIso8601String(),
          'value': 5000.0 + _random.nextInt(10000),
          'comment': 'Avance sur salaire',
        });
      }
    }
  }
}
