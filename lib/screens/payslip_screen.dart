import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import '../models/employee.dart';
import '../models/event.dart';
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

  Future<List<Event>> _fetchEvents() async {
    final data = await DatabaseHelper.instance.getEvents(widget.employee.id!);
    return data.map((e) => Event.fromMap(e)).toList();
  }

  void _pickMonth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDatePickerMode: DatePickerMode.year,
    );
    // Note: Standard DatePicker picks a day. For month picker, we might need a custom widget or just pick a day and ignore it.
    // Or simpler: Just use arrows to change month.
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fiche de Paie'),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_today),
            onPressed: _pickMonth,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => setState(() {
                    _selectedDate = DateTime(
                      _selectedDate.year,
                      _selectedDate.month - 1,
                    );
                  }),
                ),
                Text(
                  DateFormat('MMMM yyyy').format(_selectedDate),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: () => setState(() {
                    _selectedDate = DateTime(
                      _selectedDate.year,
                      _selectedDate.month + 1,
                    );
                  }),
                ),
              ],
            ),
          ),
          Expanded(child: PdfPreview(build: (format) => _generatePdf(format))),
        ],
      ),
    );
  }

  Future<Uint8List> _generatePdf(PdfPageFormat format) async {
    final pdf = pw.Document();
    final events = await _fetchEvents();
    final payrollService = PayrollService();

    // Filter for selected month
    final currentMonthEvents = events
        .where(
          (e) =>
              e.date.year == _selectedDate.year &&
              e.date.month == _selectedDate.month,
        )
        .toList();

    final netSalary = await payrollService.calculateMonthlyNetSalary(
      widget.employee,
      _selectedDate,
      events,
    );

    final currencyFormat = NumberFormat("#,##0.00", "fr_DZ");

    pdf.addPage(
      pw.Page(
        pageFormat: format,
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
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
                    pw.Text(DateFormat('MMMM yyyy').format(_selectedDate)),
                  ],
                ),
              ),
              pw.SizedBox(height: 20),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Employé:',
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      ),
                      pw.Text(
                        '${widget.employee.firstName} ${widget.employee.lastName}',
                      ),
                      pw.Text('Matricule: ${widget.employee.id}'),
                      pw.Text('Fonction: -'), // Add function if available
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Salaire de Base:',
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      ),
                      pw.Text(
                        '${currencyFormat.format(widget.employee.baseSalary)} DA',
                      ),
                      pw.Text('Jours travaillés: 22'), // Dynamic?
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 30),
              pw.TableHelper.fromTextArray(
                context: context,
                headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                headers: ['Date', 'Désignation', 'Valeur', 'Montant (Est.)'],
                data: currentMonthEvents.map((e) {
                  // Estimate amount for display
                  double amount = 0;
                  double dailyRate = widget.employee.baseSalary / 22;
                  double hourlyRate = dailyRate / 8;

                  if (e.type == EventType.heureSup)
                    amount = e.value * hourlyRate;
                  else if (e.type == EventType.jourSup)
                    amount = e.value * dailyRate;
                  else if (e.type == EventType.absence)
                    amount = -1 * e.value * dailyRate;
                  else if (e.type == EventType.retard)
                    amount = -1 * e.value * hourlyRate;
                  else if (e.type == EventType.acompte ||
                      e.type == EventType.pret)
                    amount = -1 * e.value;

                  return [
                    DateFormat('dd/MM/yyyy').format(e.date),
                    e.type.toString().split('.').last.toUpperCase(),
                    e.value.toString(),
                    currencyFormat.format(amount),
                  ];
                }).toList(),
              ),
              pw.Spacer(),
              pw.Divider(),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.end,
                children: [
                  pw.Text('Net à Payer: ', style: pw.TextStyle(fontSize: 16)),
                  pw.Text(
                    '${currencyFormat.format(netSalary)} DA',
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 20),
              pw.Text(
                'Arrêté la présente fiche de paie à la somme de:',
                style: pw.TextStyle(
                  fontSize: 10,
                  fontStyle: pw.FontStyle.italic,
                ),
              ),
              // Number to words could be added here if a package is available, but skipping for now.
            ],
          );
        },
      ),
    );

    return pdf.save();
  }
}
