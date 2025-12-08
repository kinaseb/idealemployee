import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database/database_helper.dart';
import '../models/event.dart';

class LeaveValidationScreen extends StatefulWidget {
  const LeaveValidationScreen({super.key});

  @override
  State<LeaveValidationScreen> createState() => _LeaveValidationScreenState();
}

class _LeaveValidationScreenState extends State<LeaveValidationScreen> {
  List<Map<String, dynamic>> _requests = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  Future<void> _loadRequests() async {
    setState(() => _isLoading = true);
    final db = DatabaseHelper.instance;
    // We need to join with Employee table to get names, or fetch manually
    // Since sqflite join syntax can be tricky with raw query helpers, let's fetch all and filter/enrich
    // Or better, just fetch requests and fetch employee for each (n+1 but simple for now)

    // Actually, getLeaveRequests takes an ID. We need ALL requests.
    // Let's add a getAllLeaveRequests method to DatabaseHelper later.
    // For now, let's use raw query here or assume we only validate for one employee?
    // The requirement implies a general validation screen.

    final allRequests = await (await db.database).query(
      'LeaveRequests',
      where: 'status = ?',
      whereArgs: ['En Attente'],
      orderBy: 'startDate ASC',
    );

    List<Map<String, dynamic>> enrichedRequests = [];
    for (var req in allRequests) {
      final empData = await (await db.database).query(
        'Employee',
        where: 'id = ?',
        whereArgs: [req['employeeId']],
      );
      if (empData.isNotEmpty) {
        final emp = empData.first;
        enrichedRequests.add({
          ...req,
          'employeeName': '${emp['firstName']} ${emp['lastName']}',
          'employeePhoto': emp['photoPath'],
        });
      }
    }

    if (mounted) {
      setState(() {
        _requests = enrichedRequests;
        _isLoading = false;
      });
    }
  }

  Future<void> _processRequest(
    int id,
    bool approved,
    Map<String, dynamic> request,
  ) async {
    final status = approved ? 'Approuvé' : 'Rejeté';
    await DatabaseHelper.instance.updateLeaveRequestStatus(id, status);

    if (approved) {
      // Create Event automatically
      final startDate = DateTime.parse(request['startDate']);
      final endDate = DateTime.parse(request['endDate']);
      final days = endDate.difference(startDate).inDays + 1;

      await DatabaseHelper.instance.addEvent({
        'employeeId': request['employeeId'],
        'type': EventType.conge.index,
        'date': startDate
            .toIso8601String(), // Or maybe create one event per day?
        // Usually one event with value=days is better for aggregation, but date should be start date.
        'value': days.toDouble(),
        'comment':
            'Congé validé (${request['type']}) du ${DateFormat('dd/MM').format(startDate)} au ${DateFormat('dd/MM').format(endDate)}',
      });
    }

    _loadRequests();
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Demande $status')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Validation des Congés')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _requests.isEmpty
          ? const Center(child: Text('Aucune demande en attente'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _requests.length,
              itemBuilder: (context, index) {
                final req = _requests[index];
                final start = DateTime.parse(req['startDate']);
                final end = DateTime.parse(req['endDate']);
                final days = end.difference(start).inDays + 1;

                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(child: Text(req['employeeName'][0])),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  req['employeeName'],
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                Text(
                                  req['type'],
                                  style: TextStyle(color: Colors.grey.shade600),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const Divider(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Du',
                                  style: TextStyle(color: Colors.grey),
                                ),
                                Text(
                                  DateFormat('dd/MM/yyyy').format(start),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const Icon(Icons.arrow_forward, color: Colors.grey),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text(
                                  'Au',
                                  style: TextStyle(color: Colors.grey),
                                ),
                                Text(
                                  DateFormat('dd/MM/yyyy').format(end),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '$days j',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (req['comment'] != null &&
                            req['comment'].isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Motif: ${req['comment']}',
                            style: const TextStyle(fontStyle: FontStyle.italic),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () =>
                                    _processRequest(req['id'], false, req),
                                icon: const Icon(
                                  Icons.close,
                                  color: Colors.red,
                                ),
                                label: const Text('Rejeter'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.red,
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () =>
                                    _processRequest(req['id'], true, req),
                                icon: const Icon(Icons.check),
                                label: const Text('Approuver'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green,
                                  foregroundColor: Colors.white,
                                ),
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
    );
  }
}
