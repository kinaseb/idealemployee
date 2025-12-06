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
  PayslipData? _payslipData;
  bool _isLoading = false;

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
        _payslipData = data;
        _isLoading = false;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fiche de Paie'),
        actions: [
          IconButton(
            icon: const Icon(Icons.monetization_on),
            tooltip: 'Gérer les Prêts',
            onPressed: _showLoanManagementDialog,
          ),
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
                : _payslipData != null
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
                : const Center(child: Text('Erreur de chargement')),
          ),
        ],
      ),
    );
  }

  Future<Uint8List> _generatePdfDocument() async {
    final pdf = pw.Document();
    final data = _payslipData!;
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
                headers: ['Désignation', 'Base/Taux', 'Montant'],
                data: [
                  ...data.earnings.map(
                    (e) => [
                      e.label,
                      e.rate != null
                          ? currencyFormat.format(e.rate)
                          : (e.value?.toString() ?? '-'),
                      currencyFormat.format(e.amount),
                    ],
                  ),
                  ...data.deductions.map(
                    (d) => [
                      d.label,
                      d.rate != null
                          ? currencyFormat.format(d.rate)
                          : (d.value?.toString() ?? '-'),
                      '-${currencyFormat.format(d.amount)}',
                    ],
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

                        return ListTile(
                          title: Text('${loan.totalAmount} DA'),
                          subtitle: Text(
                            'Mensualité: ${loan.monthlyAmount} DA\nMotif: ${loan.reason ?? "N/A"}',
                          ),
                          trailing: ElevatedButton(
                            onPressed: () async {
                              if (isDeferred) {
                                await DatabaseHelper.instance
                                    .removeLoanDeferral(loan.id!, monthStr);
                              } else {
                                await DatabaseHelper.instance.addLoanDeferral(
                                  loan.id!,
                                  monthStr,
                                );
                              }
                              if (mounted) {
                                Navigator.pop(context); // Close dialog
                                _loadPayslip(); // Refresh payslip
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isDeferred
                                  ? Colors.grey
                                  : Colors.orange,
                              foregroundColor: Colors.white,
                            ),
                            child: Text(
                              isDeferred ? 'Annuler Report' : 'Reporter',
                              style: const TextStyle(fontSize: 12),
                            ),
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
}
