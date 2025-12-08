import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/employee.dart';
import '../providers/employee_provider.dart';
import '../database/database_helper.dart';
import '../models/event.dart';

class LeaveBalanceDialog extends StatefulWidget {
  final Employee employee;
  final Function(double, double)? onSave;

  const LeaveBalanceDialog({super.key, required this.employee, this.onSave});

  @override
  State<LeaveBalanceDialog> createState() => _LeaveBalanceDialogState();
}

class _LeaveBalanceDialogState extends State<LeaveBalanceDialog> {
  late TextEditingController _initialBalanceController;
  late TextEditingController _takenLeaveController;
  bool _isEditing = false;
  double _accruedLeave = 0.0;
  double _calculatedTakenLeave = 0.0; // From events
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initialBalanceController = TextEditingController(
      text: widget.employee.initialLeaveBalance.toString(),
    );
    _takenLeaveController = TextEditingController();
    _calculateLeaveDetails();
  }

  Future<void> _calculateLeaveDetails() async {
    // Calculate accrued leave: 2.5 days per month worked
    final now = DateTime.now();
    final monthsWorked =
        (now.year - widget.employee.hireDate.year) * 12 +
        now.month -
        widget.employee.hireDate.month;

    // Simple calculation: 2.5 days per month.
    double accrued = (monthsWorked > 0 ? monthsWorked : 0) * 2.5;

    // Fetch taken leave from database (Events & Requests)
    final leaveRequests = await DatabaseHelper.instance.getLeaveRequests(
      widget.employee.id!,
    );
    double takenFromEvents = 0.0;
    for (var req in leaveRequests) {
      if (req['status'] == 'Approuvé') {
        final start = DateTime.parse(req['startDate']);
        final end = DateTime.parse(req['endDate']);
        final days = end.difference(start).inDays + 1;
        takenFromEvents += days;
      }
    }

    // Also check Events table for 'conge' type if not covered by requests
    // (This part depends on how you want to sync Events and LeaveRequests.
    // For now, assuming LeaveRequests is the source of truth for taken days calculation
    // or you can add logic here to sum up 'conge' events).

    if (mounted) {
      setState(() {
        _accruedLeave = accrued;
        _calculatedTakenLeave = takenFromEvents;
        // Total displayed taken = Calculated + Manual
        double totalTaken = takenFromEvents + widget.employee.manualLeaveTaken;
        _takenLeaveController.text = totalTaken.toString();
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _initialBalanceController.dispose();
    _takenLeaveController.dispose();
    super.dispose();
  }

  void _toggleEdit() {
    setState(() {
      _isEditing = !_isEditing;
    });
  }

  Future<void> _saveChanges() async {
    final newInitialBalance = double.tryParse(_initialBalanceController.text);
    final newTotalTaken = double.tryParse(_takenLeaveController.text);

    if (newInitialBalance == null || newTotalTaken == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Veuillez entrer des nombres valides.')),
      );
      return;
    }

    // Security Confirmation
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmation de Sécurité'),
        content: const Text(
          'Êtes-vous sûr de vouloir modifier les soldes ? Cette action est irréversible.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      // Calculate manual adjustment needed
      // User Input Total = Calculated + Manual
      // Manual = User Input Total - Calculated
      double newManualTaken = newTotalTaken - _calculatedTakenLeave;

      final updatedEmployee = Employee(
        id: widget.employee.id,
        firstName: widget.employee.firstName,
        lastName: widget.employee.lastName,
        photoPath: widget.employee.photoPath,
        baseSalary: widget.employee.baseSalary,
        hireDate: widget.employee.hireDate,
        weekendDays: widget.employee.weekendDays,
        isActive: widget.employee.isActive,
        phone1: widget.employee.phone1,
        phone2: widget.employee.phone2,
        address: widget.employee.address,
        birthDate: widget.employee.birthDate,
        birthPlace: widget.employee.birthPlace,
        nin: widget.employee.nin,
        ssn: widget.employee.ssn,
        bloodGroup: widget.employee.bloodGroup,
        educationLevel: widget.employee.educationLevel,
        emergencyPhone: widget.employee.emergencyPhone,
        emergencyContactName: widget.employee.emergencyContactName,
        terminationReason: widget.employee.terminationReason,
        initialLeaveBalance: newInitialBalance,
        manualLeaveTaken: newManualTaken,
      );

      if (!mounted) return;
      await Provider.of<EmployeeProvider>(
        context,
        listen: false,
      ).updateEmployee(updatedEmployee);

      // Log events for history
      if (newInitialBalance != widget.employee.initialLeaveBalance) {
        await DatabaseHelper.instance.addEvent({
          'employeeId': widget.employee.id,
          'type': EventType.modificationSolde.index,
          'date': DateTime.now().toIso8601String(),
          'value': newInitialBalance,
          'comment':
              'Modification Solde Initial: ${widget.employee.initialLeaveBalance} -> $newInitialBalance',
        });
      }

      if (newManualTaken != widget.employee.manualLeaveTaken) {
        await DatabaseHelper.instance.addEvent({
          'employeeId': widget.employee.id,
          'type': EventType.modificationSolde.index,
          'date': DateTime.now().toIso8601String(),
          'value': newManualTaken,
          'comment':
              'Ajustement Manuel Pris: ${widget.employee.manualLeaveTaken} -> $newManualTaken',
        });
      }

      if (mounted) {
        widget.onSave?.call(newInitialBalance, newManualTaken);
        Navigator.pop(context);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Soldes mis à jour.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Current Total Calculation for Display
    // We use the controller values if editing, or the stored values + calculation
    double displayedInitial =
        double.tryParse(_initialBalanceController.text) ?? 0.0;
    double displayedTaken = double.tryParse(_takenLeaveController.text) ?? 0.0;

    final currentTotal = displayedInitial + _accruedLeave - displayedTaken;

    return AlertDialog(
      title: const Text('Détails des Congés'),
      content: _isLoading
          ? const SizedBox(
              height: 100,
              child: Center(child: CircularProgressIndicator()),
            )
          : SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDetailRow(
                    'Solde Initial:',
                    _isEditing
                        ? SizedBox(
                            width: 80,
                            child: TextField(
                              controller: _initialBalanceController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(isDense: true),
                            ),
                          )
                        : Text('${widget.employee.initialLeaveBalance} jours'),
                  ),
                  _buildDetailRow(
                    'Acquis (Calculé):',
                    Text('${_accruedLeave.toStringAsFixed(1)} jours'),
                  ),
                  _buildDetailRow(
                    'Pris (Total):',
                    _isEditing
                        ? SizedBox(
                            width: 80,
                            child: TextField(
                              controller: _takenLeaveController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(isDense: true),
                            ),
                          )
                        : Text(
                            '${(_calculatedTakenLeave + widget.employee.manualLeaveTaken).toStringAsFixed(1)} jours',
                          ),
                  ),
                  if (_isEditing)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8.0),
                      child: Text(
                        '(Calculé: $_calculatedTakenLeave + Manuel: ${widget.employee.manualLeaveTaken})',
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                  const Divider(),
                  _buildDetailRow(
                    'Solde Restant:',
                    Text(
                      '${currentTotal.toStringAsFixed(1)} jours',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: Colors.green,
                      ),
                    ),
                  ),
                ],
              ),
            ),
      actions: [
        if (_isEditing)
          TextButton(onPressed: _toggleEdit, child: const Text('Annuler')),
        if (!_isEditing)
          TextButton(onPressed: _toggleEdit, child: const Text('Modifier')),
        if (_isEditing)
          ElevatedButton(
            onPressed: _saveChanges,
            child: const Text('Enregistrer'),
          ),
        if (_isEditing)
          ElevatedButton(
            onPressed: _saveChanges,
            child: const Text('Enregistrer'),
          ),
        if (!_isEditing)
          ElevatedButton.icon(
            onPressed: _showCashOutDialog,
            icon: const Icon(Icons.monetization_on),
            label: const Text('Encaisser'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
              foregroundColor: Colors.white,
            ),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Fermer'),
        ),
      ],
    );
  }

  Future<void> _showCashOutDialog() async {
    final controller = TextEditingController();
    final days = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Encaisser des Congés'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Combien de jours voulez-vous encaisser ?'),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Nombre de jours'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () {
              final val = double.tryParse(controller.text);
              if (val != null && val > 0) {
                Navigator.pop(context, val);
              }
            },
            child: const Text('Valider'),
          ),
        ],
      ),
    );

    if (days != null) {
      // 1. Deduct from balance (modificationSolde)
      // 2. Add payment event (paiementConge)

      // Calculate amount
      double dailySalary = widget.employee.baseSalary / 22;
      double amount = days * dailySalary;

      // Update manual taken to reflect deduction (or use modificationSolde event which affects calculation?)
      // Our calculation logic uses: accrued - takenFromEvents - manualTaken.
      // If we add a 'modificationSolde' event, does it affect calculation?
      // Currently _calculateLeaveDetails only looks at LeaveRequests and 'conge' events (implied).
      // Let's add logic to _calculateLeaveDetails to respect 'modificationSolde' or just update manualTaken.
      // Updating manualTaken is easier for now.

      double newManualTaken = widget.employee.manualLeaveTaken + days;

      final updatedEmployee = Employee(
        id: widget.employee.id,
        firstName: widget.employee.firstName,
        lastName: widget.employee.lastName,
        photoPath: widget.employee.photoPath,
        baseSalary: widget.employee.baseSalary,
        hireDate: widget.employee.hireDate,
        weekendDays: widget.employee.weekendDays,
        isActive: widget.employee.isActive,
        phone1: widget.employee.phone1,
        phone2: widget.employee.phone2,
        address: widget.employee.address,
        birthDate: widget.employee.birthDate,
        birthPlace: widget.employee.birthPlace,
        nin: widget.employee.nin,
        ssn: widget.employee.ssn,
        bloodGroup: widget.employee.bloodGroup,
        educationLevel: widget.employee.educationLevel,
        emergencyPhone: widget.employee.emergencyPhone,
        emergencyContactName: widget.employee.emergencyContactName,
        terminationReason: widget.employee.terminationReason,
        initialLeaveBalance: widget.employee.initialLeaveBalance,
        manualLeaveTaken: newManualTaken,
      );

      if (!mounted) return;
      await Provider.of<EmployeeProvider>(
        context,
        listen: false,
      ).updateEmployee(updatedEmployee);

      // Add Events
      await DatabaseHelper.instance.addEvent({
        'employeeId': widget.employee.id,
        'type': EventType.modificationSolde.index,
        'date': DateTime.now().toIso8601String(),
        'value':
            -days, // Negative value for deduction? No, value is usually absolute. Comment explains.
        // Wait, modificationSolde usually means "set balance to X" or "adjust by X".
        // Here we are adjusting manualTaken.
        'comment': 'Encaissement de $days jours de congé',
      });

      await DatabaseHelper.instance.addEvent({
        'employeeId': widget.employee.id,
        'type': EventType.paiementConge.index,
        'date': DateTime.now().toIso8601String(),
        'value': amount,
        'comment': 'Paiement pour $days jours de congé encaissés',
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '$days jours encaissés pour ${amount.toStringAsFixed(2)} DA',
            ),
          ),
        );
        _calculateLeaveDetails(); // Refresh UI
        widget.onSave?.call(
          widget.employee.initialLeaveBalance,
          newManualTaken,
        );
      }
    }
  }

  Widget _buildDetailRow(String label, Widget value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          value,
        ],
      ),
    );
  }
}
