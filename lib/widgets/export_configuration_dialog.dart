import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import '../models/employee.dart';
import '../providers/employee_provider.dart';
import '../database/database_helper.dart';

class ExportConfigurationDialog extends StatefulWidget {
  const ExportConfigurationDialog({super.key});

  @override
  State<ExportConfigurationDialog> createState() =>
      _ExportConfigurationDialogState();
}

class _ExportConfigurationDialogState extends State<ExportConfigurationDialog> {
  String _exportType = 'csv'; // 'csv' or 'db'
  String _scope = 'all'; // 'all' or 'single'
  Employee? _selectedEmployee;
  DateTimeRange? _dateRange;
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    final employees = Provider.of<EmployeeProvider>(context).employees;

    return AlertDialog(
      title: Text(
        'Configuration Export',
        style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Format Selection
            Text(
              'Format',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
            Row(
              children: [
                Expanded(
                  child: RadioListTile<String>(
                    title: const Text('Excel (CSV)'),
                    value: 'csv',
                    groupValue: _exportType,
                    onChanged: (v) => setState(() => _exportType = v!),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                Expanded(
                  child: RadioListTile<String>(
                    title: const Text('Base de Données'),
                    value: 'db',
                    groupValue: _exportType,
                    onChanged: (v) => setState(() => _exportType = v!),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),

            if (_exportType == 'csv') ...[
              const Divider(),
              // Scope Selection
              Text(
                'Données',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
              DropdownButtonFormField<String>(
                value: _scope,
                items: const [
                  DropdownMenuItem(
                    value: 'all',
                    child: Text('Tous les employés'),
                  ),
                  DropdownMenuItem(
                    value: 'single',
                    child: Text('Employé spécifique'),
                  ),
                ],
                onChanged: (v) => setState(() {
                  _scope = v!;
                  if (_scope == 'all') _selectedEmployee = null;
                }),
                decoration: const InputDecoration(isDense: true),
              ),

              if (_scope == 'single') ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<Employee>(
                  value: _selectedEmployee,
                  hint: const Text('Choisir un employé'),
                  items: employees.map((e) {
                    return DropdownMenuItem(
                      value: e,
                      child: Text('${e.firstName} ${e.lastName}'),
                    );
                  }).toList(),
                  onChanged: (v) => setState(() => _selectedEmployee = v),
                ),
              ],

              const SizedBox(height: 16),
              // Date Range
              Text(
                'Période (Optionnel)',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.date_range),
                label: Text(
                  _dateRange == null
                      ? 'Toute la période'
                      : '${DateFormat('dd/MM/yyyy').format(_dateRange!.start)} - ${DateFormat('dd/MM/yyyy').format(_dateRange!.end)}',
                ),
                onPressed: () async {
                  final picked = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                    initialDateRange: _dateRange,
                  );
                  if (picked != null) {
                    setState(() => _dateRange = picked);
                  }
                },
              ),
              if (_dateRange != null)
                TextButton(
                  onPressed: () => setState(() => _dateRange = null),
                  child: const Text('Effacer la période'),
                ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        ElevatedButton.icon(
          icon: _isLoading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.share),
          label: const Text('Partager'),
          onPressed: _isLoading ? null : _handleExport,
        ),
      ],
    );
  }

  Future<void> _handleExport() async {
    setState(() => _isLoading = true);
    try {
      String? filePath;
      if (_exportType == 'db') {
        filePath = await _generateDbExport();
      } else {
        filePath = await _generateCsvExport();
      }

      if (filePath != null) {
        await Share.shareXFiles([XFile(filePath)], text: 'Export Données RH');
        if (mounted) Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Erreur: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<String?> _generateDbExport() async {
    final dbFolder = await getDatabasesPath();
    final dbPath = p.join(dbFolder, 'payroll_v5.db');
    final dbFile = File(dbPath);

    if (!await dbFile.exists()) return null;

    final tempDir = await getTemporaryDirectory();
    final backupPath = p.join(
      tempDir.path,
      'backup_rh_${DateTime.now().millisecondsSinceEpoch}.db',
    );
    await dbFile.copy(backupPath);
    return backupPath;
  }

  Future<String?> _generateCsvExport() async {
    final List<List<dynamic>> rows = [];

    // Headers
    rows.add(['ID', 'Nom', 'Prénom', 'Poste', 'Date', 'Type', 'Détails']);

    // Fetch Data
    List<Map<String, dynamic>> events = [];

    if (_scope == 'all') {
      // Fetch all events for all employees (simplified for now, or iterate)
      // For simplicity in this iteration, we might just export employee list + status if no date range
      // But user asked for history. Let's fetch events.
      final db = DatabaseHelper.instance;
      // We need a custom query to join employees and events if possible, or iterate.
      // Iterating is safer with current helper structure.
      final employees = Provider.of<EmployeeProvider>(
        context,
        listen: false,
      ).employees;

      for (var emp in employees) {
        final empEvents = await db.getEvents(emp.id!);
        for (var e in empEvents) {
          _addEventRow(rows, emp, e);
        }
      }
    } else if (_selectedEmployee != null) {
      final db = DatabaseHelper.instance;
      final empEvents = await db.getEvents(_selectedEmployee!.id!);
      for (var e in empEvents) {
        _addEventRow(rows, _selectedEmployee!, e);
      }
    }

    String csvData = const ListToCsvConverter().convert(rows);
    final bom = '\uFEFF';
    final csvContent = bom + csvData;

    final tempDir = await getTemporaryDirectory();
    final fileName = 'export_rh_${DateTime.now().millisecondsSinceEpoch}.csv';
    final file = File(p.join(tempDir.path, fileName));
    await file.writeAsString(csvContent);

    return file.path;
  }

  void _addEventRow(
    List<List<dynamic>> rows,
    Employee emp,
    Map<String, dynamic> eventData,
  ) {
    final date = DateTime.parse(eventData['date']);

    // Date Filter
    if (_dateRange != null) {
      if (date.isBefore(_dateRange!.start) || date.isAfter(_dateRange!.end)) {
        return;
      }
    }

    rows.add([
      emp.id,
      emp.lastName,
      emp.firstName,
      emp.position,
      DateFormat('dd/MM/yyyy').format(date),
      _getEventTypeLabel(eventData['type']),
      eventData['description'] ?? '',
    ]);
  }

  String _getEventTypeLabel(int typeIndex) {
    // Mapping based on EventType enum in event.dart
    // 0: presence, 1: absence, 2: conge, 3: retard, 4: heureSup, 5: prime, 6: deduction, 7: ferie
    const labels = [
      'Présence',
      'Absence',
      'Congé',
      'Retard',
      'Heure Sup',
      'Prime',
      'Retenue',
      'Férié',
    ];
    if (typeIndex >= 0 && typeIndex < labels.length) return labels[typeIndex];
    return 'Autre';
  }
}
