import '../models/employee.dart';
import '../models/event.dart';
import '../models/loan.dart';
import '../database/database_helper.dart';

class PayrollService {
  /// Calculates the remaining leave balance in days.
  /// Rule: 2 days accrued per month worked.
  double calculateLeaveBalance(Employee employee, List<Event> events) {
    int monthsWorked = _calculateMonthsWorked(employee.hireDate);
    double accruedDays = monthsWorked * 2.0;

    double takenDays = 0;
    for (var event in events) {
      if (event.type == EventType.conge) {
        takenDays += event.value;
      }
    }

    return accruedDays - takenDays;
  }

  int _calculateMonthsWorked(DateTime hireDate) {
    final now = DateTime.now();
    int months = (now.year - hireDate.year) * 12 + now.month - hireDate.month;
    if (now.day < hireDate.day) months--;
    return months < 0 ? 0 : months;
  }

  /// Calculates the termination balance (Solde de tout compte).
  /// Includes payment for remaining leave days.
  double calculateTerminationBalance(
    Employee employee,
    DateTime terminationDate,
    List<Event> events,
  ) {
    double dailySalary = employee.baseSalary / 22; // Assuming 22 working days
    double balance = 0;

    // 1. Add remaining leave balance payment
    double leaveBalance = calculateLeaveBalance(employee, events);
    if (leaveBalance > 0) {
      balance += leaveBalance * dailySalary;
    }

    // 2. Add pro-rated salary for the current month (simplified)
    // In a real scenario, we'd calculate exact days worked in the termination month
    // For now, let's assume full month for simplicity or 0 if not implemented
    // balance += employee.baseSalary;

    return balance;
  }

  /// Calculates the net salary for a specific month, considering events and loans.
  Future<double> calculateMonthlyNetSalary(
    Employee employee,
    DateTime month,
    List<Event> events,
  ) async {
    double salary = employee.baseSalary;
    double dailySalary = employee.baseSalary / 22;
    double hourlySalary = dailySalary / 8;

    // 1. Process Events (Absence, Overtime, etc.)
    for (var event in events) {
      // Filter events for the specific month
      if (event.date.year == month.year && event.date.month == month.month) {
        switch (event.type) {
          case EventType.absence:
            salary -= event.value * dailySalary;
            break;
          case EventType.retard:
            salary -= event.value * hourlySalary; // Value in hours
            break;
          case EventType.heureSup:
            salary += event.value * hourlySalary * 1.5; // 150% rate example
            break;
          case EventType.jourSup:
            salary += event.value * dailySalary;
            break;
          case EventType.acompte:
            salary -= event.value;
            break;
          case EventType.pret:
            // 'pret' event might be the receiving of the loan money, usually doesn't affect net salary
            // unless it's an advance. If it's a loan, deduction is separate.
            break;
          case EventType.remboursement:
            salary -= event.value;
            break;
          case EventType.conge:
            // Paid leave doesn't reduce salary (usually)
            break;
          case EventType.pont:
            // Bridge day, usually paid
            break;
          case EventType.modificationSolde:
            // Manual leave balance modification, doesn't affect salary directly
            break;
        }
      }
    }

    // 2. Process Active Loans (Monthly Installments)
    List<Loan> loans = (await DatabaseHelper.instance.getLoans(
      employee.id!,
    )).map((e) => Loan.fromMap(e)).where((l) => l.isActive).toList();

    for (var loan in loans) {
      // Check if loan started before or in this month
      if (loan.startDate.isBefore(month) ||
          (loan.startDate.year == month.year &&
              loan.startDate.month == month.month)) {
        // Check for Deferral (Report) logic here
        // We can check if there is a specific "Report Loan" event for this month?
        // Or we can check if a "Remboursement" event was ALREADY generated/added manually?
        // For automation: We deduct unless explicitly deferred.

        // Simplified: Deduct monthly amount
        salary -= loan.monthlyAmount;
      }
    }

    return salary < 0 ? 0 : salary;
  }
}
