import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/employee.dart';
import '../models/event.dart';
import '../models/loan.dart';
import '../database/database_helper.dart';
import '../services/payroll_service.dart';
import 'employee_form_screen.dart';
import 'event_form_screen.dart';
import '../widgets/leave_balance_dialog.dart';
import 'payslip_screen.dart';
import 'history_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import 'leave_request_screen.dart';

class EmployeeDetailScreen extends StatefulWidget {
  final Employee employee;

  const EmployeeDetailScreen({super.key, required this.employee});

  @override
  State<EmployeeDetailScreen> createState() => _EmployeeDetailScreenState();
}

class _EmployeeDetailScreenState extends State<EmployeeDetailScreen>
    with SingleTickerProviderStateMixin {
  late Employee _employee;
  late TabController _tabController;
  List<Event> _events = [];
  List<Loan> _loans = [];
  bool _isLoading = true;
  double _leaveBalance = 0;

  @override
  void initState() {
    super.initState();
    _employee = widget.employee;
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      setState(() {});
    });
    _refreshData();
  }

  Future<void> _refreshData() async {
    setState(() => _isLoading = true);
    final db = DatabaseHelper.instance;

    // Refresh Employee Data
    final employeeData = await db.database.then(
      (db) => db.query('Employee', where: 'id = ?', whereArgs: [_employee.id]),
    );

    if (employeeData.isNotEmpty) {
      _employee = Employee.fromMap(employeeData.first);
    }

    final eventsData = await db.getEvents(_employee.id!);
    final loansData = await db.getLoans(_employee.id!);

    final events = eventsData.map((e) => Event.fromMap(e)).toList();
    final loans = loansData.map((e) => Loan.fromMap(e)).toList();

    final payrollService = PayrollService();
    final leaveBalance = payrollService.calculateLeaveBalance(
      _employee,
      events,
    );

    if (mounted) {
      setState(() {
        _events = events;
        _loans = loans;
        _leaveBalance = leaveBalance;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          'Détails de l\'employé',
          style: GoogleFonts.poppins(
            color: Colors.black,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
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
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFF1A237E),
          unselectedLabelColor: Colors.grey,
          indicatorColor: const Color(0xFF1A237E),
          labelStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600),
          tabs: const [
            Tab(text: 'Info'),
            Tab(text: 'Contrat'),
            Tab(text: 'Historique'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildInfoTab(),
                _buildContractTab(),
                _buildHistoryTab(),
              ],
            ),
      floatingActionButton: _tabController.index == 2
          ? FloatingActionButton.extended(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => EventFormScreen(employee: _employee),
                  ),
                );
                if (result == true) _refreshData();
              },
              label: const Text('Nouveau Mouvement'),
              icon: const Icon(Icons.add),
              backgroundColor: const Color(0xFF1A237E),
            )
          : null,
    );
  }

  Widget _buildInfoTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildProfileHeader(),
          const SizedBox(height: 24),
          _buildSectionTitle('Accès Rapide'),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildActionButton(
                  icon: Icons.receipt_long,
                  label: 'Fiche Paie',
                  color: Colors.orange,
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
                  icon: Icons.monetization_on,
                  label: 'Prêts',
                  color: Colors.purple,
                  onTap: () {
                    // Show loans dialog or screen
                    _showLoansDialog();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildActionButton(
                  icon: Icons.beach_access,
                  label: 'Congés',
                  color: Colors.teal,
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (_) => LeaveBalanceDialog(
                        employee: _employee,
                        onSave: (balance, taken) async {
                          _refreshData();
                        },
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildActionButton(
                  icon: Icons.history,
                  label: 'Historique',
                  color: Colors.blue,
                  onTap: () {
                    _tabController.animateTo(2); // Switch to History tab
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildActionButton(
                  icon: Icons.add_alert,
                  label: 'Signaler Mvt',
                  color: Colors.redAccent,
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
            ],
          ),
          const SizedBox(height: 24),
          _buildSectionTitle('Informations Personnelles'),
          _buildInfoCard([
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
            _buildInfoRow('Tél 1', _employee.phone1 ?? 'N/A', isPhone: true),
            _buildInfoRow('Tél 2', _employee.phone2 ?? 'N/A', isPhone: true),
          ]),
          const SizedBox(height: 24),
          _buildSectionTitle('Urgence'),
          _buildInfoCard([
            _buildInfoRow('Contact', _employee.emergencyContactName ?? 'N/A'),
            _buildInfoRow(
              'Tél Urgence',
              _employee.emergencyPhone ?? 'N/A',
              isPhone: true,
            ),
          ]),
        ],
      ),
    );
  }

  Widget _buildContractTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildSectionTitle('Informations Professionnelles'),
          _buildInfoCard([
            _buildInfoRow('Poste', _employee.position ?? 'Employé'),
            _buildInfoRow(
              'Date d\'Embauche',
              DateFormat('dd/MM/yyyy').format(_employee.hireDate),
            ),
            _buildInfoRow(
              'Salaire de Base',
              '${_employee.baseSalary.toStringAsFixed(2)} DA',
            ),
            _buildInfoRow('NIN', _employee.nin ?? 'N/A'),
            _buildInfoRow('NSS', _employee.ssn ?? 'N/A'),
            _buildInfoRow('Jours Weekend', _employee.weekendDays.join(", ")),
          ]),
          const SizedBox(height: 24),
          _buildSectionTitle('Actions Rapides'),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildActionButton(
                  icon: Icons.picture_as_pdf,
                  label: 'Fiche Paie',
                  color: Colors.orange,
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
                  label: 'Solde de tout compte',
                  color: Colors.purple,
                  onTap: _calculateTermination,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildActionButton(
                  icon: Icons.calendar_today,
                  label: 'Gestion Congés',
                  color: Colors.teal,
                  onTap: () async {
                    await showDialog(
                      context: context,
                      builder: (_) => LeaveBalanceDialog(employee: _employee),
                    );
                    _refreshData();
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildActionButton(
                  icon: Icons.add_circle_outline,
                  label: 'Demande Congé',
                  color: Colors.orange,
                  onTap: () async {
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => LeaveRequestScreen(employee: _employee),
                      ),
                    );
                    if (result == true) _refreshData();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildActionButton(
                  icon: Icons.add_alert,
                  label: 'Signaler Mouvement',
                  color: Colors.redAccent,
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
            ],
          ),
          const SizedBox(height: 24),
          _buildLoansSection(),
        ],
      ),
    );
  }

  Widget _buildHistoryTab() {
    if (_events.isEmpty) {
      return Center(
        child: Text(
          'Aucun historique disponible.',
          style: GoogleFonts.poppins(color: Colors.grey),
        ),
      );
    }
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _events.length,
            itemBuilder: (context, index) {
              final event = _events[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: _getColorForEvent(
                      event.type,
                    ).withOpacity(0.1),
                    child: Icon(
                      _getIconForEvent(event.type),
                      color: _getColorForEvent(event.type),
                      size: 20,
                    ),
                  ),
                  title: Text(
                    _getEventTitle(event.type),
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    DateFormat('dd/MM/yyyy').format(event.date),
                    style: GoogleFonts.poppins(color: Colors.grey),
                  ),
                  trailing: event.value > 0
                      ? Text(
                          '${event.value}',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        )
                      : null,
                ),
              );
            },
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => HistoryScreen(employee: _employee),
                  ),
                );
              },
              icon: const Icon(Icons.history),
              label: const Text('Voir tout l\'historique'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1A237E),
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showLoansDialog() async {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Gestion des Prêts',
                style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add_circle, color: Color(0xFF1A237E)),
              onPressed: () {
                Navigator.pop(context);
                _addLoan();
              },
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: _loans.isEmpty
              ? Text(
                  'Aucun prêt en cours.',
                  style: GoogleFonts.poppins(color: Colors.grey),
                )
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: _loans.length,
                  itemBuilder: (context, index) {
                    final loan = _loans[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Colors.orange,
                          child: Icon(
                            Icons.monetization_on,
                            color: Colors.white,
                          ),
                        ),
                        title: Text('${loan.totalAmount} DA'),
                        subtitle: Text(
                          'Mensualité: ${loan.monthlyAmount} DA\n${loan.reason ?? ""}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, color: Colors.blue),
                              onPressed: () {
                                Navigator.pop(context);
                                _editLoan(loan);
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () {
                                Navigator.pop(context);
                                _deleteLoan(loan);
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  Future<void> _addLoan() async {
    final amountController = TextEditingController();
    final monthlyController = TextEditingController();
    final monthsController = TextEditingController();
    final reasonController = TextEditingController();
    bool calculateByDuration = false;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Text(
              'Nouveau Prêt',
              style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: amountController,
                    decoration: const InputDecoration(
                      labelText: 'Montant Total (DA)',
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (val) {
                      if (calculateByDuration &&
                          monthsController.text.isNotEmpty) {
                        final total = double.tryParse(val) ?? 0;
                        final months = int.tryParse(monthsController.text) ?? 1;
                        if (months > 0) {
                          monthlyController.text = (total / months)
                              .toStringAsFixed(2);
                        }
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Checkbox(
                        value: calculateByDuration,
                        onChanged: (val) {
                          setState(() {
                            calculateByDuration = val ?? false;
                            if (calculateByDuration) {
                              monthlyController.clear();
                            } else {
                              monthsController.clear();
                            }
                          });
                        },
                      ),
                      Text(
                        'Calculer par durée (mois)',
                        style: GoogleFonts.poppins(fontSize: 12),
                      ),
                    ],
                  ),
                  if (calculateByDuration)
                    TextField(
                      controller: monthsController,
                      decoration: const InputDecoration(
                        labelText: 'Nombre de mois',
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (val) {
                        final total =
                            double.tryParse(amountController.text) ?? 0;
                        final months = int.tryParse(val) ?? 0;
                        if (months > 0) {
                          monthlyController.text = (total / months)
                              .toStringAsFixed(2);
                        }
                      },
                    )
                  else
                    TextField(
                      controller: monthlyController,
                      decoration: const InputDecoration(
                        labelText: 'Retenue Mensuelle (DA)',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  TextField(
                    controller: reasonController,
                    decoration: const InputDecoration(labelText: 'Motif'),
                  ),
                ],
              ),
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
                    if (mounted) Navigator.pop(context);
                  }
                },
                child: const Text('Ajouter'),
              ),
            ],
          );
        },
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
        title: Text(
          'Modifier le Prêt',
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: amountController,
                decoration: const InputDecoration(
                  labelText: 'Montant Total (DA)',
                ),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: monthlyController,
                decoration: const InputDecoration(
                  labelText: 'Retenue Mensuelle (DA)',
                ),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: reasonController,
                decoration: const InputDecoration(labelText: 'Motif'),
              ),
              const SizedBox(height: 20),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.calendar_today, color: Colors.orange),
                title: const Text('Reporter une échéance'),
                subtitle: const Text('Sauter le mois en cours'),
                onTap: () async {
                  // Logic to defer current month
                  final currentMonth = DateFormat(
                    'yyyy-MM',
                  ).format(DateTime.now());
                  await DatabaseHelper.instance.addLoanDeferral(
                    loan.id!,
                    currentMonth,
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Échéance reportée pour $currentMonth'),
                    ),
                  );
                  Navigator.pop(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.check_circle, color: Colors.green),
                title: const Text('Soldé le prêt'),
                subtitle: const Text('Marquer comme terminé'),
                onTap: () async {
                  final updatedLoan = loan.toMap();
                  updatedLoan['isActive'] = 0; // Set to inactive
                  await DatabaseHelper.instance.updateLoan(updatedLoan);
                  _refreshData();
                  if (mounted) Navigator.pop(context);
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.swap_horiz, color: Colors.teal),
                title: const Text('Rembourser via Congés'),
                subtitle: const Text('Utiliser le solde pour réduire la dette'),
                onTap: () {
                  Navigator.pop(context);
                  _repayLoanWithLeave(loan);
                },
              ),
            ],
          ),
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
                final updatedLoan = loan.toMap();
                updatedLoan['totalAmount'] = total;
                updatedLoan['monthlyAmount'] = monthly;
                updatedLoan['reason'] = reasonController.text;

                await DatabaseHelper.instance.updateLoan(updatedLoan);
                _refreshData();
                if (mounted) Navigator.pop(context);
              }
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }

  Future<void> _repayLoanWithLeave(Loan loan) async {
    final daysController = TextEditingController();
    final double dailySalary = _employee.baseSalary / 22;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          double amount = 0;
          final days = double.tryParse(daysController.text) ?? 0;
          if (days > 0) amount = days * dailySalary;

          return AlertDialog(
            title: const Text('Rembourser via Congés'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Solde actuel: ${_leaveBalance.toStringAsFixed(1)} jours',
                    style: const TextStyle(color: Colors.grey),
                  ),
                  Text(
                    'Taux Journalier: ${dailySalary.toStringAsFixed(2)} DA',
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: daysController,
                    decoration: const InputDecoration(
                      labelText: 'Nombre de jours à utiliser',
                      suffixText: 'jours',
                    ),
                    keyboardType: TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (val) => setState(() {}),
                  ),
                  const SizedBox(height: 20),
                  if (days > 0)
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.teal.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'Montant du Remboursement:',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            '${amount.toStringAsFixed(2)} DA',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.teal,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'Nouveau solde prêt: ${(loan.totalAmount - amount).toStringAsFixed(2)} DA',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Annuler'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final daysToTake = double.tryParse(daysController.text);
                  if (daysToTake != null && daysToTake > 0) {
                    final amountToRepay = daysToTake * dailySalary;

                    // 1. Update Loan
                    final updatedLoan = loan.toMap();
                    updatedLoan['totalAmount'] =
                        (loan.totalAmount - amountToRepay) < 0
                        ? 0
                        : (loan.totalAmount - amountToRepay);
                    if (updatedLoan['totalAmount'] == 0) {
                      updatedLoan['isActive'] = 0; // Close loan if paid
                    }
                    await DatabaseHelper.instance.updateLoan(updatedLoan);

                    // 2. Deduct Leave (Add Conge Event)
                    await DatabaseHelper.instance.addEvent({
                      'employeeId': _employee.id,
                      'type': EventType.conge.index,
                      'date': DateTime.now().toIso8601String(),
                      'value': daysToTake,
                      'comment':
                          'Remboursement Prêt (${amountToRepay.toStringAsFixed(2)} DA)',
                    });

                    // 3. Add History Event (RemboursementParConge)
                    await DatabaseHelper.instance.addEvent({
                      'employeeId': _employee.id,
                      'type': EventType.remboursementParConge.index,
                      'date': DateTime.now().toIso8601String(),
                      'value': amountToRepay, // Value in Money
                      'comment': 'Remboursement via $daysToTake jours de congé',
                    });

                    _refreshData();
                    if (mounted) {
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Remboursement effectué avec succès.'),
                        ),
                      );
                    }
                  }
                },
                child: const Text('Valider'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _deleteLoan(Loan loan) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmer'),
        content: const Text('Supprimer ce prêt ?'),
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

  Widget _buildProfileHeader() {
    return Column(
      children: [
        Hero(
          tag: 'avatar_${_employee.id}',
          child: CircleAvatar(
            radius: 50,
            backgroundImage: _employee.photoPath != null
                ? FileImage(File(_employee.photoPath!))
                : null,
            backgroundColor: const Color(0xFF1E88E5),
            child: _employee.photoPath == null
                ? Text(
                    _employee.firstName[0],
                    style: GoogleFonts.poppins(
                      fontSize: 40,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  )
                : null,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          '${_employee.firstName} ${_employee.lastName}',
          style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        Text(
          _employee.position ?? 'Employé',
          style: GoogleFonts.poppins(fontSize: 16, color: Colors.grey),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildStatusBadge(
              _employee.isActive ? 'Actif' : 'Inactif',
              _employee.isActive ? Colors.green : Colors.grey,
            ),
            const SizedBox(width: 12),
            _buildStatusBadge(
              'Solde: ${_leaveBalance.toStringAsFixed(1)} j',
              Colors.blue,
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_employee.phone1 != null && _employee.phone1!.isNotEmpty)
          ElevatedButton.icon(
            onPressed: () => launchUrl(Uri.parse('tel:${_employee.phone1}')),
            icon: const Icon(Icons.phone),
            label: const Text('Appeler'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStatusBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        text,
        style: GoogleFonts.poppins(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF1A237E),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoCard(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildInfoRow(String label, String value, {bool isPhone = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: GoogleFonts.poppins(
                color: Colors.grey.shade600,
                fontSize: 14,
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: isPhone && value != 'N/A'
                  ? () => launchUrl(Uri.parse('tel:$value'))
                  : null,
              child: Text(
                value,
                style: GoogleFonts.poppins(
                  color: isPhone && value != 'N/A'
                      ? Colors.blue
                      : Colors.black87,
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                  decoration: isPhone && value != 'N/A'
                      ? TextDecoration.underline
                      : null,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 0,
      ),
    );
  }

  Widget _buildLoansSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Prêts en Cours',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1A237E),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add_circle, color: Color(0xFF1A237E)),
              onPressed: _addLoan,
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_loans.isEmpty)
          Text(
            'Aucun prêt actif.',
            style: GoogleFonts.poppins(color: Colors.grey),
          )
        else
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _loans.length,
            itemBuilder: (context, index) {
              final loan = _loans[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.monetization_on,
                      color: Colors.orange,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    '${loan.totalAmount} DA',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Mensualité: ${loan.monthlyAmount} DA',
                    style: GoogleFonts.poppins(fontSize: 12),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () => _deleteLoan(loan),
                  ),
                ),
              );
            },
          ),
      ],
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
        title: Text(
          'Solde de tout compte',
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Montant à payer:', style: GoogleFonts.poppins()),
            const SizedBox(height: 8),
            Text(
              '${balance.toStringAsFixed(2)} DA',
              style: GoogleFonts.poppins(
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

  Color _getColorForEvent(EventType type) {
    switch (type) {
      case EventType.absence:
        return Colors.red;
      case EventType.retard:
        return Colors.orange;
      case EventType.heureSup:
      case EventType.jourSup:
        return Colors.green;
      case EventType.conge:
        return Colors.blue;
      case EventType.absenceRegularisee:
        return Colors.purple;
      case EventType.remboursementParConge:
        return Colors.teal;
      default:
        return Colors.grey;
    }
  }

  IconData _getIconForEvent(EventType type) {
    switch (type) {
      case EventType.absence:
        return Icons.cancel;
      case EventType.retard:
        return Icons.access_time;
      case EventType.heureSup:
        return Icons.timer;
      case EventType.jourSup:
        return Icons.calendar_today;
      case EventType.conge:
        return Icons.beach_access;
      case EventType.absenceRegularisee:
        return Icons.check_circle_outline;
      case EventType.remboursementParConge:
        return Icons.swap_horiz;
      default:
        return Icons.info;
    }
  }

  String _getEventTitle(EventType type) {
    switch (type) {
      case EventType.absence:
        return 'Absence';
      case EventType.retard:
        return 'Retard';
      case EventType.heureSup:
        return 'Heure Sup.';
      case EventType.jourSup:
        return 'Jour Sup.';
      case EventType.conge:
        return 'Congé';
      case EventType.absenceRegularisee:
        return 'Absence Régul.';
      case EventType.remboursementParConge:
        return 'Remb. par Congé';
      case EventType.paiementConge:
        return 'Paiement Congé';
      case EventType.acompte:
        return 'Acompte';
      case EventType.pret:
        return 'Prêt';
      case EventType.remboursement:
        return 'Remboursement';
      case EventType.pont:
        return 'Pont';
      case EventType.modificationSolde:
        return 'Modif. Solde';
    }
  }
}
