import 'package:flutter/material.dart';
import '../models/employee.dart';
import '../models/event.dart';
import '../models/loan.dart';
import '../models/leave_request.dart';
import '../database/database_helper.dart';

class EmployeeProvider with ChangeNotifier {
  List<Employee> _employees = [];
  List<Employee> _filteredEmployees = [];
  bool _isLoading = false;

  List<Employee> get employees => _filteredEmployees;
  bool get isLoading => _isLoading;
  String get filterStatus => _filterStatus;

  String _searchQuery = '';
  String _filterStatus = 'Tous'; // Tous, Actifs, En Arrêt

  EmployeeProvider();

  Future<void> fetchEmployees() async {
    _isLoading = true;
    notifyListeners();

    final db = await DatabaseHelper.instance.database;
    final result = await db.query('Employee', orderBy: 'firstName ASC');

    _employees = result.map((json) => Employee.fromMap(json)).toList();
    _applyFilters();

    _isLoading = false;
    notifyListeners();
  }

  Future<void> addEmployee(Employee employee) async {
    final db = await DatabaseHelper.instance.database;
    final id = await db.insert('Employee', employee.toMap());

    // Optimistic update / Local update
    final newEmployee = employee.copyWith(id: id);
    _employees.add(newEmployee);
    _applyFilters();
    notifyListeners();
  }

  Future<void> updateEmployee(Employee employee) async {
    final db = await DatabaseHelper.instance.database;
    await db.update(
      'Employee',
      employee.toMap(),
      where: 'id = ?',
      whereArgs: [employee.id],
    );

    // Local update
    final index = _employees.indexWhere((e) => e.id == employee.id);
    if (index != -1) {
      _employees[index] = employee;
      _applyFilters();
      notifyListeners();
    }
  }

  Future<void> deleteEmployee(int id) async {
    final db = await DatabaseHelper.instance.database;
    await db.delete('Employee', where: 'id = ?', whereArgs: [id]);

    // Local update
    _employees.removeWhere((e) => e.id == id);
    _applyFilters();
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    _applyFilters();
    notifyListeners();
  }

  void setFilterStatus(String status) {
    _filterStatus = status;
    _applyFilters();
    notifyListeners();
  }

  void _applyFilters() {
    _filteredEmployees = _employees.where((emp) {
      final matchesSearch =
          emp.firstName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          emp.lastName.toLowerCase().contains(_searchQuery.toLowerCase());

      bool matchesStatus = true;
      if (_filterStatus == 'Actifs') {
        matchesStatus = emp.isActive;
      } else if (_filterStatus == 'En Arrêt') {
        matchesStatus = !emp.isActive;
      }
      // "Dettes en cours" logic would go here if we had debt info in Employee or joined query

      return matchesSearch && matchesStatus;
    }).toList();
  }

  Future<void> regularizeAbsence(Event absenceEvent) async {
    // 1. Update Absence -> AbsenceRegularisee
    final updatedEvent = absenceEvent.toMap();
    updatedEvent['type'] = EventType.absenceRegularisee.index;
    updatedEvent['comment'] =
        '${absenceEvent.comment ?? ""} (Régularisé en Congé)';
    await DatabaseHelper.instance.updateEvent(updatedEvent);

    // 2. Add Conge Event
    await DatabaseHelper.instance.addEvent({
      'employeeId': absenceEvent.employeeId,
      'type': EventType.conge.index,
      'date': absenceEvent.date.toIso8601String(),
      'value': absenceEvent.value,
      'comment':
          'Régularisation Absence du ${absenceEvent.date.toString().split(' ')[0]}',
    });

    notifyListeners();
  }

  Future<void> payLoanWithLeave(
    Loan loan,
    double amountToRepay,
    double daysToTake,
  ) async {
    // 1. Update Loan
    final updatedLoan = loan.toMap();
    updatedLoan['totalAmount'] = (loan.totalAmount - amountToRepay) < 0
        ? 0
        : (loan.totalAmount - amountToRepay);

    if (updatedLoan['totalAmount'] == 0) {
      updatedLoan['isActive'] = 0; // Close loan if paid
    }
    await DatabaseHelper.instance.updateLoan(updatedLoan);

    // 2. Deduct Leave (Add Conge Event)
    await DatabaseHelper.instance.addEvent({
      'employeeId': loan.employeeId,
      'type': EventType.conge.index,
      'date': DateTime.now().toIso8601String(),
      'value': daysToTake,
      'comment': 'Remboursement Prêt (${amountToRepay.toStringAsFixed(2)} DA)',
    });

    // 3. Add History Event (RemboursementParConge)
    await DatabaseHelper.instance.addEvent({
      'employeeId': loan.employeeId,
      'type': EventType.remboursementParConge.index,
      'date': DateTime.now().toIso8601String(),
      'value': amountToRepay, // Value in Money
      'comment': 'Remboursement via $daysToTake jours de congé',
    });

    notifyListeners();
  }

  Future<double> getRemainingLeaveBalance(int employeeId) async {
    final db = await DatabaseHelper.instance.database;

    // 1. Get Employee
    final employeeMaps = await db.query(
      'Employee',
      where: 'id = ?',
      whereArgs: [employeeId],
    );
    if (employeeMaps.isEmpty) return 0.0;
    final employee = Employee.fromMap(employeeMaps.first);

    // 2. Calculate Accrued Leave (2 days per month)
    final now = DateTime.now();
    // Calculate difference in months
    int monthsWorked =
        (now.year - employee.hireDate.year) * 12 +
        now.month -
        employee.hireDate.month;
    if (now.day < employee.hireDate.day) {
      monthsWorked--;
    }
    // Ensure non-negative
    if (monthsWorked < 0) monthsWorked = 0;

    final double accruedLeave = monthsWorked * 2.0;

    // 3. Calculate Taken Leave
    double takenLeave = employee.manualLeaveTaken;

    // 3a. From Approved Leave Requests
    final leaveRequestsMaps = await db.query(
      'LeaveRequests',
      where: 'employeeId = ? AND status = ?',
      whereArgs: [employeeId, 'Approuvé'],
    );

    for (var map in leaveRequestsMaps) {
      final request = LeaveRequest.fromMap(map);
      takenLeave += request.durationInDays;
    }

    // 3b. From Events (Conge type) - e.g. regularization or loan repayment
    final eventsMaps = await db.query(
      'Events',
      where: 'employeeId = ? AND type = ?',
      whereArgs: [employeeId, EventType.conge.index],
    );

    for (var map in eventsMaps) {
      takenLeave += (map['value'] as num).toDouble();
    }

    return employee.initialLeaveBalance + accruedLeave - takenLeave;
  }
}
