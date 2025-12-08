import 'package:flutter/material.dart';
import '../models/employee.dart';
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
}
