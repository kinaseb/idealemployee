import '../models/employee.dart';
import '../models/event.dart';
import '../models/loan.dart';
import '../models/payslip_data.dart';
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
          case EventType.paiementConge:
            salary += event.value;
            break;
          case EventType.absenceRegularisee:
            break;
          case EventType.remboursementParConge:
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

  Future<PayslipData> calculatePayslip(
    Employee employee,
    DateTime month,
    List<Event> events,
  ) async {
    double baseSalary = employee.baseSalary;
    double dailyRate = baseSalary / 22;
    double hourlyRate = dailyRate / 8;

    List<PayslipLine> earnings = [];
    List<PayslipLine> deductions = [];

    // Base Salary
    earnings.add(PayslipLine(label: 'Salaire de Base', amount: baseSalary));

    double currentSalary = baseSalary;

    // Process Events (Grouped)
    Map<EventType, List<Event>> groupedEvents = {};
    for (var event in events) {
      if (event.date.year == month.year && event.date.month == month.month) {
        if (!groupedEvents.containsKey(event.type)) {
          groupedEvents[event.type] = [];
        }
        groupedEvents[event.type]!.add(event);
      }
    }

    groupedEvents.forEach((type, typeEvents) {
      double totalValue = typeEvents.fold(0, (sum, e) => sum + e.value);

      switch (type) {
        case EventType.absence:
          double amount = totalValue * dailyRate;
          deductions.add(
            PayslipLine(
              label: 'Absence (Total: $totalValue jours)',
              value: totalValue,
              rate: dailyRate,
              amount: amount,
            ),
          );
          currentSalary -= amount;
          break;
        case EventType.retard:
          double amount = totalValue * hourlyRate;
          deductions.add(
            PayslipLine(
              label: 'Retard (Total: $totalValue heures)',
              value: totalValue,
              rate: hourlyRate,
              amount: amount,
            ),
          );
          currentSalary -= amount;
          break;
        case EventType.heureSup:
          double amount = totalValue * hourlyRate * 1.5;
          earnings.add(
            PayslipLine(
              label: 'Heures Sup (Total: $totalValue h @ 150%)',
              value: totalValue,
              rate: hourlyRate * 1.5,
              amount: amount,
            ),
          );
          currentSalary += amount;
          break;
        case EventType.jourSup:
          double amount = totalValue * dailyRate;
          earnings.add(
            PayslipLine(
              label: 'Jours Sup (Total: $totalValue j)',
              value: totalValue,
              rate: dailyRate,
              amount: amount,
            ),
          );
          currentSalary += amount;
          break;
        case EventType.acompte:
          deductions.add(
            PayslipLine(label: 'Acompte (Total)', amount: totalValue),
          );
          currentSalary -= totalValue;
          break;
        case EventType.remboursement:
          deductions.add(
            PayslipLine(label: 'Remboursement (Total)', amount: totalValue),
          );
          currentSalary -= totalValue;
          break;
        case EventType.paiementConge:
          earnings.add(
            PayslipLine(label: 'Encaissement Congés', amount: totalValue),
          );
          currentSalary += totalValue;
          break;
        case EventType.absenceRegularisee:
          break;
        case EventType.remboursementParConge:
          break;
        default:
          break;
      }
    });

    // Process Loans with Deferral Check
    List<Loan> loans = (await DatabaseHelper.instance.getLoans(
      employee.id!,
    )).map((e) => Loan.fromMap(e)).where((l) => l.isActive).toList();

    final monthStr = "${month.year}-${month.month.toString().padLeft(2, '0')}";

    for (var loan in loans) {
      // Check if deferred
      final deferrals = await DatabaseHelper.instance.getLoanDeferrals(
        loan.id!,
      );
      if (deferrals.contains(monthStr)) {
        continue; // Skip this month
      }

      if (loan.startDate.isBefore(month) ||
          (loan.startDate.year == month.year &&
              loan.startDate.month == month.month)) {
        deductions.add(
          PayslipLine(
            label: 'Prêt (${loan.reason ?? "Avance"})',
            amount: loan.monthlyAmount,
          ),
        );
        currentSalary -= loan.monthlyAmount;
      }
    }

    // Calculate Totals
    double totalEarnings = earnings.fold(0, (sum, item) => sum + item.amount);
    double totalDeductions = deductions.fold(
      0,
      (sum, item) => sum + item.amount,
    );

    return PayslipData(
      period: month,
      baseSalary: baseSalary,
      dailyRate: dailyRate,
      hourlyRate: hourlyRate,
      workedDays: 22, // Simplified
      earnings: earnings,
      deductions: deductions,
      grossSalary:
          totalEarnings, // Simplified, assuming base is part of earnings
      totalDeductions: totalDeductions,
      netSalary: currentSalary < 0 ? 0 : currentSalary,
    );
  }
}
