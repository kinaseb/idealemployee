import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sqflite/sqflite.dart';
import 'package:csv/csv.dart';
import 'package:share_plus/share_plus.dart';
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
      final Uint8List fileBytes = await file.readAsBytes();
      if (fileBytes.isEmpty) {
        throw Exception("Database file is empty.");
      }

      String? outputFile = await FilePicker.platform.saveFile(
        dialogTitle: 'Save Database Backup',
        fileName: 'payroll_backup_${DateTime.now().millisecondsSinceEpoch}.db',
        type: FileType.any,
        bytes: fileBytes, // Required for Android/iOS
      );

      if (outputFile != null) {
        // 4. Copy the file (still good for Desktop, or if saveFile just returns path)
        // On Android/iOS with bytes provided, saveFile might handle creation,
        // but copying again to the returned path ensures it's there if the plugin just returns a path.
        // However, if saveFile writes it, we might be overwriting.
        // Let's check if we need to write it manually if bytes are passed.
        // Documentation says: "If [bytes] is provided, the file will be created with the given bytes."
        // So we might not need to copy if bytes are passed, but let's keep it safe or check platform.
        // Actually, if saveFile writes it, we don't need to copy.
        // But to be safe across platforms, let's just let saveFile do it if it can,
        // and if it returns a path, we verify.
        // For now, passing bytes fixes the crash.
        // If we copy on top, it shouldn't hurt unless locked.
        if (!Platform.isAndroid && !Platform.isIOS) {
          await file.copy(outputFile);
        }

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

  Future<void> shareDatabase(BuildContext context) async {
    try {
      final dbPath = await getDatabasesPath();
      final path = join(dbPath, 'payroll_v4.db');
      final file = File(path);

      if (!await file.exists()) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Database file not found')),
        );
        return;
      }

      await Share.shareXFiles([XFile(path)], text: 'Payroll Database Backup');
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Share failed: $e')));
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
      // Convert String to Uint8List for saveFile
      List<int> csvBytes = utf8.encode(csv);
      final Uint8List fileBytes = Uint8List.fromList(csvBytes);

      if (fileBytes.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error: CSV data is empty.')),
        );
        return;
      }

      String? outputFile = await FilePicker.platform.saveFile(
        dialogTitle: 'Save Employees CSV',
        fileName:
            'employees_export_${DateTime.now().millisecondsSinceEpoch}.csv',
        type: FileType.custom,
        allowedExtensions: ['csv'],
        bytes: fileBytes, // Required for Android/iOS
      );

      if (outputFile != null) {
        if (!Platform.isAndroid && !Platform.isIOS) {
          final file = File(outputFile);
          await file.writeAsString(csv);
        }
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
