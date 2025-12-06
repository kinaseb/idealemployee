import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart'; // Added for Provider
import '../models/employee.dart';
import '../models/event.dart';
import '../models/loan.dart'; // Added Loan model
import '../database/database_helper.dart';
import '../services/payroll_service.dart';
import '../providers/employee_provider.dart'; // Added EmployeeProvider
import 'employee_form_screen.dart';
import 'event_form_screen.dart';
import 'payslip_screen.dart';
import 'history_screen.dart';
import 'package:url_launcher/url_launcher.dart';

class EmployeeDetailScreen extends StatefulWidget {
  final Employee employee;

  const EmployeeDetailScreen({super.key, required this.employee});

  @override
  State<EmployeeDetailScreen> createState() => _EmployeeDetailScreenState();
}

class _EmployeeDetailScreenState extends State<EmployeeDetailScreen> {
  late Employee _employee;
  List<Event> _events = [];
  List<Loan> _loans = []; // Added loans list
  bool _isLoading = true;
  double _leaveBalance = 0; // Added leave balance

  @override
  void initState() {
    super.initState();
    _employee = widget.employee;
    _refreshData();
  }

  Future<void> _refreshData() async {
    setState(() => _isLoading = true);
    final db = DatabaseHelper.instance;
    final eventsData = await db.getEvents(_employee.id!);
    final loansData = await db.getLoans(_employee.id!); // Fetch loans

    final events = eventsData.map((e) => Event.fromMap(e)).toList();
    final loans = loansData.map((e) => Loan.fromMap(e)).toList();

    final payrollService = PayrollService();
    final leaveBalance = payrollService.calculateLeaveBalance(
      _employee,
      events,
    );

    setState(() {
      _events = events;
      _loans = loans;
      _leaveBalance = leaveBalance;
      _isLoading = false;
    });
  }

  Future<void> _updateSalary() async {
    final controller = TextEditingController(
      text: _employee.baseSalary.toString(),
    );
    final reasonController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Augmenter Salaire'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'Nouveau Salaire (DA)',
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Motif (ex: Promotion)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              final newSalary = double.tryParse(controller.text);
              if (newSalary != null && newSalary != _employee.baseSalary) {
                // 1. Add to History
                await DatabaseHelper.instance.addSalaryHistory({
                  'employeeId': _employee.id,
                  'oldSalary': _employee.baseSalary,
                  'newSalary': newSalary,
                  'changeDate': DateTime.now().toIso8601String(),
                  'reason': reasonController.text,
                });

                // 2. Update Employee
                final updatedEmployee = Employee(
                  id: _employee.id,
                  firstName: _employee.firstName,
                  lastName: _employee.lastName,
                  photoPath: _employee.photoPath,
                  baseSalary: newSalary,
                  hireDate: _employee.hireDate,
                  weekendDays: _employee.weekendDays,
                  isActive: _employee.isActive,
                  phone1: _employee.phone1,
                  phone2: _employee.phone2,
                  address: _employee.address,
                  birthDate: _employee.birthDate,
                  birthPlace: _employee.birthPlace,
                  nin: _employee.nin,
                  ssn: _employee.ssn,
                  bloodGroup: _employee.bloodGroup,
                  educationLevel: _employee.educationLevel,
                  emergencyPhone: _employee.emergencyPhone,
                  emergencyContactName: _employee.emergencyContactName,
                  terminationReason: _employee.terminationReason,
                );

                await Provider.of<EmployeeProvider>(
                  context,
                  listen: false,
                ).updateEmployee(updatedEmployee);

                setState(() {
                  _employee = updatedEmployee;
                });

                Navigator.pop(context);
              }
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }

  Future<void> _addLoan() async {
    final amountController = TextEditingController();
    final monthlyController = TextEditingController();
    final reasonController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nouveau Prêt'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountController,
              decoration: const InputDecoration(
                labelText: 'Montant Total (DA)',
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: monthlyController,
              decoration: const InputDecoration(
                labelText: 'Retenue Mensuelle (DA)',
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(labelText: 'Motif'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              final total = double.tryParse(amountController.text);
              final monthly = double.tryParse(monthlyController.text);

              if (total != null && monthly != null) {
                await DatabaseHelper.instance.addLoan({
                  'employeeId': _employee.id,
                  'totalAmount': total,
                  'monthlyAmount': monthly,
                  'startDate': DateTime.now().toIso8601String(),
                  'isActive': 1,
                  'reason': reasonController.text,
                });
                _refreshData();
                Navigator.pop(context);
              }
            },
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
  }

  void _calculateTermination() {
    final service = PayrollService();
    final balance = service.calculateTerminationBalance(
      _employee,
      DateTime.now(),
      _events,
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Solde de tout compte'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Employé: ${_employee.firstName} ${_employee.lastName}'),
            Text('Date: ${DateFormat('dd/MM/yyyy').format(DateTime.now())}'),
            const SizedBox(height: 16),
            Text(
              'Montant: ${balance.toStringAsFixed(2)} DA',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.green,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: Text('${_employee.firstName} ${_employee.lastName}'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit, color: Color(0xFF1A237E)),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => EmployeeFormScreen(employee: _employee),
                ),
              );
              _refreshData();
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(),
            const SizedBox(height: 24),
            _buildActionButtons(),
            const SizedBox(height: 24),
            _buildCollapsibleDetails(),
            const SizedBox(height: 24),
            _buildLoansSection(), // Added Loans Section
            const SizedBox(height: 24),
            _buildRecentEvents(),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => HistoryScreen(employee: _employee),
            ),
          );
        },
        label: const Text(
          'Historique Complet',
          style: TextStyle(color: Colors.white),
        ),
        icon: const Icon(Icons.history, color: Colors.white),
        backgroundColor: const Color(0xFF1A237E),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Hero(
            tag: 'avatar_${_employee.id}',
            child: CircleAvatar(
              radius: 40,
              backgroundImage: _employee.photoPath != null
                  ? FileImage(File(_employee.photoPath!))
                  : null,
              child: _employee.photoPath == null
                  ? Text(
                      _employee.firstName[0],
                      style: const TextStyle(fontSize: 32),
                    )
                  : null,
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_employee.firstName} ${_employee.lastName}',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF263238),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      'Salaire: ${_employee.baseSalary.toStringAsFixed(2)} DA',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit_note, color: Colors.blue),
                      onPressed: _updateSalary,
                      tooltip: 'Augmenter Salaire',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _employee.isActive
                            ? Colors.green.shade50
                            : Colors.red.shade50,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _employee.isActive
                              ? Colors.green.shade200
                              : Colors.red.shade200,
                        ),
                      ),
                      child: Text(
                        _employee.isActive ? "Actif" : "En Arrêt",
                        style: TextStyle(
                          color: _employee.isActive ? Colors.green : Colors.red,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Text(
                        "Congés: ${_leaveBalance.toStringAsFixed(1)} j",
                        style: TextStyle(
                          color: Colors.blue.shade800,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    return Row(
      children: [
        Expanded(
          child: _buildActionButton(
            icon: Icons.event,
            label: 'Événement',
            color: Colors.blue.shade50,
            iconColor: Colors.blue,
            onTap: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => EventFormScreen(employee: _employee),
                ),
              );
              if (result == true) _refreshData();
            },
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildActionButton(
            icon: Icons.picture_as_pdf,
            label: 'Fiche Paie',
            color: Colors.orange.shade50,
            iconColor: Colors.orange,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PayslipScreen(employee: _employee),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildActionButton(
            icon: Icons.calculate,
            label: 'Solde',
            color: Colors.purple.shade50,
            iconColor: Colors.purple,
            onTap: _calculateTermination,
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(icon, color: iconColor),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                color: iconColor,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCollapsibleDetails() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: Colors.white,
      child: ExpansionTile(
        leading: const Icon(Icons.person_outline, color: Color(0xFF1A237E)),
        title: const Text(
          'Détails Employé',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF263238),
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                _buildInfoSection('Informations Personnelles', [
                  _buildInfoRow(
                    'Âge',
                    _employee.age != null ? '${_employee.age} ans' : 'N/A',
                  ),
                  _buildInfoRow(
                    'Date de Naissance',
                    _employee.birthDate != null
                        ? DateFormat('dd/MM/yyyy').format(_employee.birthDate!)
                        : 'N/A',
                  ),
                  _buildInfoRow('Lieu', _employee.birthPlace ?? 'N/A'),
                  _buildInfoRow('Adresse', _employee.address ?? 'N/A'),
                  _buildInfoRow(
                    'Tél 1',
                    _employee.phone1 ?? 'N/A',
                    isPhone: true,
                  ),
                  _buildInfoRow(
                    'Tél 2',
                    _employee.phone2 ?? 'N/A',
                    isPhone: true,
                  ),
                ]),
                const SizedBox(height: 16),
                _buildInfoSection('Informations Professionnelles', [
                  _buildInfoRow(
                    'Date d\'Embauche',
                    DateFormat('dd/MM/yyyy').format(_employee.hireDate),
                  ),
                  _buildInfoRow('NIN', _employee.nin ?? 'N/A'),
                  _buildInfoRow('NSS', _employee.ssn ?? 'N/A'),
                  _buildInfoRow(
                    'Groupe Sanguin',
                    _employee.bloodGroup ?? 'N/A',
                  ),
                  _buildInfoRow(
                    'Niveau d\'Étude',
                    _employee.educationLevel ?? 'N/A',
                  ),
                  _buildInfoRow(
                    'Jours Weekend',
                    _employee.weekendDays.join(", "),
                  ),
                  if (_employee.terminationReason != null)
                    _buildInfoRow('Motif Départ', _employee.terminationReason!),
                ]),
                const SizedBox(height: 16),
                _buildInfoSection('Urgence', [
                  _buildInfoRow(
                    'Contact',
                    _employee.emergencyContactName ?? 'N/A',
                  ),
                  _buildInfoRow(
                    'Tél Urgence',
                    _employee.emergencyPhone ?? 'N/A',
                    isPhone: true,
                  ),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoansSection() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Prêts en Cours',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF263238),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add_circle, color: Color(0xFF1A237E)),
                  onPressed: _addLoan,
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_loans.isEmpty)
              const Text('Aucun prêt actif.')
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _loans.length,
                itemBuilder: (context, index) {
                  final loan = _loans[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.monetization_on,
                      color: Colors.orange,
                    ),
                    title: Text(
                      '${loan.totalAmount} DA (${loan.monthlyAmount}/mois)',
                    ),
                    subtitle: Text(
                      'Début: ${DateFormat('dd/MM/yyyy').format(loan.startDate)}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.blue),
                          onPressed: () => _editLoan(loan),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deleteLoan(loan),
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _editLoan(Loan loan) async {
    final amountController = TextEditingController(
      text: loan.totalAmount.toString(),
    );
    final monthlyController = TextEditingController(
      text: loan.monthlyAmount.toString(),
    );
    final reasonController = TextEditingController(text: loan.reason);

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Modifier Prêt'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountController,
              decoration: const InputDecoration(
                labelText: 'Montant Total (DA)',
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: monthlyController,
              decoration: const InputDecoration(
                labelText: 'Retenue Mensuelle (DA)',
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(labelText: 'Motif'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              final total = double.tryParse(amountController.text);
              final monthly = double.tryParse(monthlyController.text);

              if (total != null && monthly != null) {
                await DatabaseHelper.instance.updateLoan({
                  'id': loan.id,
                  'employeeId': _employee.id,
                  'totalAmount': total,
                  'monthlyAmount': monthly,
                  'startDate': loan.startDate.toIso8601String(),
                  'isActive': loan.isActive ? 1 : 0,
                  'reason': reasonController.text,
                });
                _refreshData();
                Navigator.pop(context);
              }
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteLoan(Loan loan) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmer la suppression'),
        content: const Text('Êtes-vous sûr de vouloir supprimer ce prêt ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await DatabaseHelper.instance.deleteLoan(loan.id!);
      _refreshData();
    }
  }

  Widget _buildInfoSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Color(0xFF1A237E),
          ),
        ),
        const Divider(),
        ...children,
      ],
    );
  }

  Widget _buildInfoRow(String label, String value, {bool isPhone = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          Expanded(
            child: isPhone && value != 'N/A'
                ? InkWell(
                    onTap: () => _makePhoneCall(value),
                    child: Row(
                      children: [
                        const Icon(Icons.phone, size: 16, color: Colors.blue),
                        const SizedBox(width: 4),
                        Text(
                          value,
                          style: const TextStyle(
                            color: Colors.blue,
                            fontWeight: FontWeight.bold,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ],
                    ),
                  )
                : Text(value, style: const TextStyle(color: Color(0xFF263238))),
          ),
        ],
      ),
    );
  }

  Future<void> _makePhoneCall(String phoneNumber) async {
    // Keep only digits and +
    final sanitizedNumber = phoneNumber.replaceAll(RegExp(r'[^\d+]'), '');
    final Uri launchUri = Uri(scheme: 'tel', path: sanitizedNumber);
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible de lancer l\'appel')),
        );
      }
    }
  }

  Widget _buildRecentEvents() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Événements Récents',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF263238),
          ),
        ),
        const SizedBox(height: 12),
        if (_isLoading)
          const Center(child: CircularProgressIndicator())
        else if (_events.isEmpty)
          const Center(child: Text('Aucun événement récent.'))
        else
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _events.take(5).length,
            itemBuilder: (context, index) {
              final event = _events[index];
              return Card(
                elevation: 0,
                color: Colors.white,
                margin: const EdgeInsets.only(bottom: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _getIconForEvent(event.type),
                      color: Colors.blue,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    event.type.toString().split('.').last.toUpperCase(),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(DateFormat('dd/MM/yyyy').format(event.date)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${event.value}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (value) async {
                          if (value == 'edit') {
                            final result = await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => EventFormScreen(
                                  employee: _employee,
                                  event: event,
                                ),
                              ),
                            );
                            if (result == true) _refreshData();
                          } else if (value == 'delete') {
                            final confirm = await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: const Text('Supprimer Événement'),
                                content: const Text(
                                  'Êtes-vous sûr de vouloir supprimer cet événement ?',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, false),
                                    child: const Text('Annuler'),
                                  ),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.red,
                                    ),
                                    onPressed: () =>
                                        Navigator.pop(context, true),
                                    child: const Text('Supprimer'),
                                  ),
                                ],
                              ),
                            );

                            if (confirm == true) {
                              await DatabaseHelper.instance.deleteEvent(
                                event.id!,
                              );
                              _refreshData();
                            }
                          }
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem(
                            value: 'edit',
                            child: Text('Modifier'),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text(
                              'Supprimer',
                              style: TextStyle(color: Colors.red),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  IconData _getIconForEvent(EventType type) {
    switch (type) {
      case EventType.absence:
        return Icons.cancel_outlined;
      case EventType.retard:
        return Icons.timer_outlined;
      case EventType.heureSup:
        return Icons.access_time;
      case EventType.pret:
        return Icons.money_off;
      default:
        return Icons.event;
    }
  }
}
