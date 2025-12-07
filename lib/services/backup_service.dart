import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sqflite/sqflite.dart';
import 'package:csv/csv.dart';
import '../database/database_helper.dart';

class BackupService {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  // --- Database Export/Import ---

  Future<void> exportDatabase(BuildContext context) async {
    try {
      // 1. Get current database path
      final dbPath = await getDatabasesPath();
      final path = join(dbPath, 'payroll_v4.db');
      final file = File(path);

      if (!await file.exists()) {
        throw Exception("Database file not found at $path");
      }

      // 2. Request Storage Permission (Android 10+ doesn't need WRITE_EXTERNAL_STORAGE for Downloads, but good to check)
      // For Android 11+ (API 30+), Manage External Storage might be needed for broad access,
      // but for simple export to Downloads/Documents, we can use SAF or just copy if allowed.
      // Here we'll try to save to a user-selected folder or default to Downloads.

      if (Platform.isAndroid) {
        // Check for storage permissions if needed (mostly for older Android versions)
        var status = await Permission.storage.status;
        if (!status.isGranted) {
          status = await Permission.storage.request();
          if (!status.isGranted) {
            // If denied, we might still be able to use SAF via file_picker to save?
            // Or just show error.
            // For now, let's proceed and handle errors if they occur.
          }
        }
      }

      // 3. Pick a directory to save the file
      String? outputFile = await FilePicker.platform.saveFile(
        dialogTitle: 'Save Database Backup',
        fileName: 'payroll_backup_${DateTime.now().millisecondsSinceEpoch}.db',
        type: FileType.any,
      );

      if (outputFile != null) {
        // 4. Copy the file
        await file.copy(outputFile);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Database exported successfully to $outputFile'),
          ),
        );
      } else {
        // User canceled
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }

  Future<void> importDatabase(BuildContext context) async {
    try {
      // 1. Pick the database file
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType
            .any, // .db files might not have a specific mime type recognized everywhere
      );

      if (result != null && result.files.single.path != null) {
        File sourceFile = File(result.files.single.path!);

        // Basic validation (check extension or header if possible, but extension is a start)
        if (!sourceFile.path.endsWith('.db')) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Invalid file format. Please select a .db file.'),
            ),
          );
          return;
        }

        // 2. Close existing connection
        await _dbHelper.close();

        // 3. Get database path
        final dbPath = await getDatabasesPath();
        final path = join(dbPath, 'payroll_v4.db');
        final targetFile = File(path);

        // 4. Replace file
        await sourceFile.copy(targetFile.path);

        // 5. Re-open connection (accessing database property triggers init)
        await _dbHelper.database;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Database imported successfully. Please restart the app if you see issues.',
            ),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Import failed: $e')));
      // Try to re-open DB if it crashed
      try {
        await _dbHelper.database;
      } catch (_) {}
    }
  }

  // --- CSV Export/Import ---

  Future<void> exportEmployeesToCsv(BuildContext context) async {
    try {
      final db = await _dbHelper.database;
      final List<Map<String, dynamic>> employees = await db.query('Employee');

      if (employees.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No employees to export.')),
        );
        return;
      }

      // Convert to List<List<dynamic>>
      List<List<dynamic>> rows = [];

      // Header
      rows.add(employees.first.keys.toList());

      // Data
      for (var row in employees) {
        rows.add(row.values.toList());
      }

      String csv = const ListToCsvConverter().convert(rows);

      // Save file
      String? outputFile = await FilePicker.platform.saveFile(
        dialogTitle: 'Save Employees CSV',
        fileName:
            'employees_export_${DateTime.now().millisecondsSinceEpoch}.csv',
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );

      if (outputFile != null) {
        final file = File(outputFile);
        await file.writeAsString(csv);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Employees exported to $outputFile')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('CSV Export failed: $e')));
    }
  }

  Future<void> importEmployeesFromCsv(BuildContext context) async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );

      if (result != null && result.files.single.path != null) {
        final file = File(result.files.single.path!);
        final csvString = await file.readAsString();
        List<List<dynamic>> rows = const CsvToListConverter().convert(
          csvString,
        );

        if (rows.isEmpty || rows.length < 2) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('CSV file is empty or missing data.')),
          );
          return;
        }

        // Assume first row is header
        List<dynamic> headers = rows.first;
        List<List<dynamic>> data = rows.sublist(1);

        int successCount = 0;
        int failCount = 0;

        for (var row in data) {
          try {
            Map<String, dynamic> employeeMap = {};
            for (int i = 0; i < headers.length; i++) {
              if (i < row.length) {
                employeeMap[headers[i].toString()] = row[i];
              }
            }

            // Remove 'id' to allow auto-increment if it's a new entry,
            // OR keep it to update? For now, let's assume we are adding new or updating if ID exists.
            // But 'insert' usually fails on duplicate ID unless we use conflictAlgorithm.
            // Let's try to insert and ignore ID if it conflicts, or maybe just remove ID to always insert new?
            // User requirement was "Import", usually implies restore or add.
            // Let's remove ID to avoid conflicts and treat as new entries for safety,
            // unless we want to support updates.
            // For simplicity: Remove ID, treat as new.
            employeeMap.remove('id');

            await _dbHelper.addEmployee(employeeMap);
            successCount++;
          } catch (e) {
            print("Error importing row: $e");
            failCount++;
          }
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Imported $successCount employees. Failed: $failCount',
            ),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('CSV Import failed: $e')));
    }
  }
}
