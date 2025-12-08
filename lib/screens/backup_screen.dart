import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/backup_service.dart';
import '../providers/employee_provider.dart';

class BackupScreen extends StatelessWidget {
  const BackupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final backupService = BackupService();

    return Scaffold(
      appBar: AppBar(title: const Text('Sauvegarde et Restauration')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Sauvegarde de la base de données',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              const Text(
                'Sauvegardez une copie complète de vos données ou restaurez à partir d\'une sauvegarde précédente.',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () => backupService.exportDatabase(context),
                icon: const Icon(Icons.upload_file),
                label: const Text('Exporter la base de données (Sauvegarde)'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: () => backupService.shareDatabase(context),
                icon: const Icon(Icons.share),
                label: const Text('Exporter et Partager'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  backgroundColor: Colors.blue.shade100,
                  foregroundColor: Colors.blue.shade900,
                ),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: () async {
                  await backupService.importDatabase(context);
                  if (context.mounted) {
                    // Refresh the employee list to reflect changes
                    Provider.of<EmployeeProvider>(
                      context,
                      listen: false,
                    ).fetchEmployees();
                  }
                },
                icon: const Icon(Icons.download),
                label: const Text('Importer la base de données (Restauration)'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  backgroundColor: Colors.orange.shade100,
                  foregroundColor: Colors.orange.shade900,
                ),
              ),
              const Divider(height: 40, thickness: 2),
              const Text(
                'Données Tableur',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              const Text(
                'Exporter les données des employés en CSV ou importer de nouveaux employés.',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () => backupService.exportEmployeesToCsv(context),
                icon: const Icon(Icons.table_chart),
                label: const Text('Exporter les employés en CSV'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: () => backupService.importEmployeesFromCsv(context),
                icon: const Icon(Icons.file_upload),
                label: const Text('Importer les employés depuis CSV'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
