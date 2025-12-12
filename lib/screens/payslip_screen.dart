import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import '../models/employee.dart';
import '../models/event.dart';
import '../models/loan.dart';
import '../models/payslip_data.dart';
import '../database/database_helper.dart';
import '../services/payroll_service.dart';

class PayslipScreen extends StatefulWidget {
  final Employee employee;

  const PayslipScreen({super.key, required this.employee});

  @override
  State<PayslipScreen> createState() => _PayslipScreenState();
}

class _PayslipScreenState extends State<PayslipScreen> {
  DateTime _selectedDate = DateTime.now();
  List<PayslipLine> _earnings = [];
  List<PayslipLine> _deductions = [];
  bool _isLoading = false;
  bool _isPdfMode = false;

  @override
  void initState() {
    super.initState();
    _loadPayslip();
  }

  Future<void> _loadPayslip() async {
    setState(() => _isLoading = true);
    final db = DatabaseHelper.instance;
    final eventsData = await db.getEvents(widget.employee.id!);
    final events = eventsData.map((e) => Event.fromMap(e)).toList();

    final payrollService = PayrollService();
    final data = await payrollService.calculatePayslip(
      widget.employee,
      _selectedDate,
      events,
    );

    if (mounted) {
      setState(() {
        _earnings = data.earnings;
        _deductions = data.deductions;
        _isLoading = false;
        _isPdfMode = false;
      });
    }
  }

  void _changeMonth(int offset) {
    setState(() {
      _selectedDate = DateTime(
        _selectedDate.year,
        _selectedDate.month + offset,
      );
    });
    _loadPayslip();
  }

  void _addEarning() {
    setState(() {
      _earnings.add(PayslipLine(label: 'Nouvelle Prime', amount: 0));
    });
  }

  void _addDeduction() {
    setState(() {
      _deductions.add(PayslipLine(label: 'Nouvelle Retenue', amount: 0));
    });
  }

  void _removeEarning(int index) {
    setState(() {
      _earnings.removeAt(index);
    });
  }

  void _removeDeduction(int index) {
    setState(() {
      _deductions.removeAt(index);
    });
  }

  double get _totalEarnings =>
      _earnings.fold(0, (sum, item) => sum + item.amount);
  double get _totalDeductions =>
      _deductions.fold(0, (sum, item) => sum + item.amount);
  double get _netSalary =>
      (_totalEarnings - _totalDeductions).clamp(0, double.infinity);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isPdfMode ? 'Aperçu PDF' : 'Édition Fiche de Paie'),
        leading: _isPdfMode
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => setState(() => _isPdfMode = false),
              )
            : const BackButton(),
        actions: [
          if (!_isPdfMode) ...[
            IconButton(
              icon: const Icon(Icons.event_busy),
              tooltip: 'Gérer les Absences',
              onPressed: _showAbsenceManagementDialog,
            ),
            IconButton(
              icon: const Icon(Icons.monetization_on),
              tooltip: 'Gérer les Prêts',
              onPressed: _showLoanManagementDialog,
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          // Month Selector
          Container(
            padding: const EdgeInsets.all(16),
            color: Theme.of(context).cardColor,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => _changeMonth(-1),
                ),
                const SizedBox(width: 16),
                Text(
                  DateFormat(
                    'MMMM yyyy',
                    'fr_FR',
                  ).format(_selectedDate).toUpperCase(),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 16),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => _changeMonth(1),
                ),
              ],
            ),
          ),

          // Content
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _isPdfMode
                ? PdfPreview(
                    build: (format) => _generatePdfDocument(),
                    canChangeOrientation: false,
                    canChangePageFormat: false,
                    allowSharing: true,
                    allowPrinting: true,
                    initialPageFormat: PdfPageFormat.a4,
                    pdfFileName:
                        'fiche_paie_${widget.employee.lastName}_${DateFormat('MM_yyyy').format(_selectedDate)}.pdf',
                  )
                : _buildEditor(),
          ),
        ],
      ),
      floatingActionButton: !_isPdfMode && !_isLoading
          ? FloatingActionButton.extended(
              onPressed: () => setState(() => _isPdfMode = true),
              label: const Text('Générer PDF'),
              icon: const Icon(Icons.picture_as_pdf),
            )
          : null,
    );
  }

  Widget _buildEditor() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('Gains', onAdd: _addEarning),
          ..._earnings.asMap().entries.map((entry) {
            final index = entry.key;
            final item = entry.value;
            return _buildLineItem(
              item,
              (val) => setState(() => _earnings[index] = val),
              () => _removeEarning(index),
            );
          }),
          const Divider(height: 32),
          _buildSectionTitle('Retenues', onAdd: _addDeduction),
          ..._deductions.asMap().entries.map((entry) {
            final index = entry.key;
            final item = entry.value;
            return _buildLineItem(
              item,
              (val) => setState(() => _deductions[index] = val),
              () => _removeDeduction(index),
            );
          }),
          const Divider(height: 32),
          _buildSummary(),
          const SizedBox(height: 80), // Space for FAB
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, {required VoidCallback onAdd}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        IconButton(
          icon: const Icon(Icons.add_circle, color: Colors.blue),
          onPressed: onAdd,
        ),
      ],
    );
  }

  Widget _buildLineItem(
    PayslipLine item,
    ValueChanged<PayslipLine> onChanged,
    VoidCallback onRemove,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: TextFormField(
                initialValue: item.label,
                decoration: const InputDecoration(labelText: 'Libellé'),
                onChanged: (val) => onChanged(
                  PayslipLine(
                    label: val,
                    amount: item.amount,
                    rate: item.rate,
                    value: item.value,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: TextFormField(
                initialValue: item.amount.toStringAsFixed(2),
                decoration: const InputDecoration(labelText: 'Montant'),
                keyboardType: TextInputType.number,
                onChanged: (val) {
                  final amount = double.tryParse(val) ?? 0;
                  onChanged(
                    PayslipLine(
                      label: item.label,
                      amount: amount,
                      rate: item.rate,
                      value: item.value,
                    ),
                  );
                },
              ),
            ),
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: onRemove,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummary() {
    return Card(
      color: Colors.blue.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            _buildSummaryRow('Total Gains', _totalEarnings),
            _buildSummaryRow(
              'Total Retenues',
              _totalDeductions,
              isDeduction: true,
            ),
            const Divider(),
            _buildSummaryRow('NET À PAYER', _netSalary, isBold: true),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(
    String label,
    double amount, {
    bool isDeduction = false,
    bool isBold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              fontSize: isBold ? 18 : 14,
              color: Colors.black87,
            ),
          ),
          Text(
            '${isDeduction ? "-" : ""}${amount.toStringAsFixed(2)} DA',
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              fontSize: isBold ? 18 : 14,
              color: isDeduction ? Colors.red : Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  Future<Uint8List> _generatePdfDocument() async {
    final pdf = pw.Document();
    // Use current state values
    final data = PayslipData(
      period: _selectedDate,
      baseSalary: widget.employee.baseSalary,
      dailyRate: 0, // Not critical for PDF display if not used directly
      hourlyRate: 0,
      workedDays: 22,
      earnings: _earnings,
      deductions: _deductions,
      grossSalary: _totalEarnings,
      totalDeductions: _totalDeductions,
      netSalary: _netSalary,
    );

    final currencyFormat = NumberFormat("#,##0.00", "fr_DZ");

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Header
              pw.Header(
                level: 0,
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Fiche de Paie',
                      style: pw.TextStyle(
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      DateFormat(
                        'MMMM yyyy',
                        'fr_FR',
                      ).format(data.period).toUpperCase(),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 20),

              // Employee Info
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Employé: ${widget.employee.firstName} ${widget.employee.lastName}',
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      ),
                      pw.Text('Matricule: ${widget.employee.id}'),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('Fonction: ${widget.employee.position ?? "-"}'),
                      pw.Text(
                        'Salaire Base: ${currencyFormat.format(data.baseSalary)} DA',
                      ),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 30),

              // Table
              pw.TableHelper.fromTextArray(
                context: context,
                headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                headers: ['Désignation', 'Montant'],
                data: [
                  ...data.earnings.map(
                    (e) => [e.label, currencyFormat.format(e.amount)],
                  ),
                  ...data.deductions.map(
                    (d) => [d.label, '-${currencyFormat.format(d.amount)}'],
                  ),
                ],
              ),

              pw.Spacer(),
              pw.Divider(),

              // Net
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.end,
                children: [
                  pw.Text(
                    'NET À PAYER: ',
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    '${currencyFormat.format(data.netSalary)} DA',
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  Future<void> _showLoanManagementDialog() async {
    // Fetch active loans
    final loansData = await DatabaseHelper.instance.getLoans(
      widget.employee.id!,
    );
    final loans = loansData
        .map((e) => Loan.fromMap(e))
        .where((l) => l.isActive)
        .toList();

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Gestion des Prêts'),
        content: SizedBox(
          width: double.maxFinite,
          child: loans.isEmpty
              ? const Text('Aucun prêt actif.')
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: loans.length,
                  itemBuilder: (context, index) {
                    final loan = loans[index];
                    return FutureBuilder<List<String>>(
                      future: DatabaseHelper.instance.getLoanDeferrals(
                        loan.id!,
                      ),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final monthStr =
                            "${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}";
                        final isDeferred = snapshot.data!.contains(monthStr);

                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: Column(
                            children: [
                              ListTile(
                                title: Text('${loan.totalAmount} DA'),
                                subtitle: Text(
                                  'Mensualité: ${loan.monthlyAmount} DA\nMotif: ${loan.reason ?? "N/A"}',
                                ),
                              ),
                              ButtonBar(
                                children: [
                                  TextButton.icon(
                                    onPressed: () async {
                                      if (isDeferred) {
                                        await DatabaseHelper.instance
                                            .removeLoanDeferral(
                                              loan.id!,
                                              monthStr,
                                            );
                                      } else {
                                        await DatabaseHelper.instance
                                            .addLoanDeferral(
                                              loan.id!,
                                              monthStr,
                                            );
                                      }
                                      if (mounted) {
                                        Navigator.pop(context); // Close dialog
                                        _loadPayslip(); // Refresh payslip
                                      }
                                    },
                                    icon: Icon(
                                      isDeferred
                                          ? Icons.restore
                                          : Icons.pause_circle,
                                      color: isDeferred
                                          ? Colors.green
                                          : Colors.orange,
                                    ),
                                    label: Text(
                                      isDeferred
                                          ? 'Annuler Report'
                                          : 'Reporter',
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () {
                                      Navigator.pop(context);
                                      _repayLoanWithLeave(loan);
                                    },
                                    icon: const Icon(
                                      Icons.swap_horiz,
                                      color: Colors.teal,
                                    ),
                                    label: const Text('Payer via Congés'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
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

  Future<void> _showAbsenceManagementDialog() async {
    // Fetch absences for the selected month
    final eventsData = await DatabaseHelper.instance.getEvents(
      widget.employee.id!,
    );
    final absences = eventsData
        .map((e) => Event.fromMap(e))
        .where(
          (e) =>
              e.type == EventType.absence &&
              e.date.year == _selectedDate.year &&
              e.date.month == _selectedDate.month,
        )
        .toList();

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Gestion des Absences du Mois'),
        content: SizedBox(
          width: double.maxFinite,
          child: absences.isEmpty
              ? const Text('Aucune absence ce mois-ci.')
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: absences.length,
                  itemBuilder: (context, index) {
                    final absence = absences[index];
                    return ListTile(
                      leading: const Icon(Icons.cancel, color: Colors.red),
                      title: Text(
                        'Absence du ${DateFormat('dd/MM/yyyy').format(absence.date)}',
                      ),
                      subtitle: Text('${absence.value} jour(s)'),
                      trailing: IconButton(
                        icon: const Icon(Icons.transform, color: Colors.blue),
                        tooltip: 'Convertir en Congé',
                        onPressed: () async {
                          Navigator.pop(context);
                          await _convertAbsenceToLeave(absence);
                        },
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

  Future<void> _convertAbsenceToLeave(Event event) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Régulariser l\'absence'),
        content: Text(
          'Voulez-vous convertir cette absence du ${DateFormat('dd/MM/yyyy').format(event.date)} en jour de congé ?\n\nCela déduira ${event.value} jour(s) du solde de congé au lieu du salaire.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Convertir'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      // 1. Update Absence -> AbsenceRegularisee
      final updatedEvent = event.toMap();
      updatedEvent['type'] = EventType.absenceRegularisee.index;
      updatedEvent['comment'] = '${event.comment ?? ""} (Régularisé en Congé)';
      await DatabaseHelper.instance.updateEvent(updatedEvent);

      // 2. Add Conge Event
      await DatabaseHelper.instance.addEvent({
        'employeeId': event.employeeId,
        'type': EventType.conge.index,
        'date': event.date.toIso8601String(),
        'value': event.value,
        'comment':
            'Régularisation Absence du ${DateFormat('dd/MM/yyyy').format(event.date)}',
      });

      // 3. Refresh
      _loadPayslip();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Absence convertie en congé avec succès.'),
          ),
        );
      }
    }
  }

  Future<void> _repayLoanWithLeave(Loan loan) async {
    final daysController = TextEditingController();
    final double dailySalary = widget.employee.baseSalary / 22;

    // Need to fetch current leave balance first
    final eventsData = await DatabaseHelper.instance.getEvents(
      widget.employee.id!,
    );
    final events = eventsData.map((e) => Event.fromMap(e)).toList();
    final payrollService = PayrollService();
    final leaveBalance = payrollService.calculateLeaveBalance(
      widget.employee,
      events,
    );

    if (!mounted) return;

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
                    'Solde actuel: ${leaveBalance.toStringAsFixed(1)} jours',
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
                      'employeeId': widget.employee.id,
                      'type': EventType.conge.index,
                      'date': DateTime.now().toIso8601String(),
                      'value': daysToTake,
                      'comment':
                          'Remboursement Prêt (${amountToRepay.toStringAsFixed(2)} DA)',
                    });

                    // 3. Add History Event (RemboursementParConge)
                    await DatabaseHelper.instance.addEvent({
                      'employeeId': widget.employee.id,
                      'type': EventType.remboursementParConge.index,
                      'date': DateTime.now().toIso8601String(),
                      'value': amountToRepay, // Value in Money
                      'comment': 'Remboursement via $daysToTake jours de congé',
                    });

                    _loadPayslip();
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
}
