import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/employee.dart';
import '../models/event.dart';
import '../database/database_helper.dart';

class HistoryScreen extends StatefulWidget {
  final Employee employee;

  const HistoryScreen({super.key, required this.employee});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Map<String, dynamic>> _salaryHistory = [];
  List<Map<String, dynamic>> _leaveRequests = [];
  List<Event> _movements = [];
  bool _isLoading = true;

  // Movement Filters
  EventType? _selectedEventType;
  DateTimeRange? _selectedDateRange;
  bool _isGridView = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _fetchHistory();
  }

  Future<void> _fetchHistory() async {
    setState(() => _isLoading = true);
    final salaryData = await DatabaseHelper.instance.getSalaryHistory(
      widget.employee.id!,
    );
    final leaveData = await DatabaseHelper.instance.getLeaveRequests(
      widget.employee.id!,
    );
    final eventData = await DatabaseHelper.instance.getEvents(
      widget.employee.id!,
    );

    setState(() {
      _salaryHistory = salaryData;
      _leaveRequests = leaveData;
      _movements = eventData.map((e) => Event.fromMap(e)).toList();
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Historique - ${widget.employee.firstName}'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Salaires'),
            Tab(text: 'Congés'),
            Tab(text: 'Mouvements'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildSalaryHistory(),
                _buildLeaveHistory(),
                _buildMovementsHistory(),
              ],
            ),
    );
  }

  Widget _buildSalaryHistory() {
    if (_salaryHistory.isEmpty) {
      return const Center(child: Text('Aucun historique de salaire.'));
    }
    return ListView.builder(
      itemCount: _salaryHistory.length,
      itemBuilder: (context, index) {
        final item = _salaryHistory[index];
        final date = DateTime.parse(item['changeDate']);
        final oldSal = item['oldSalary'];
        final newSal = item['newSalary'];
        final reason = item['reason'] ?? '';

        return Card(
          margin: const EdgeInsets.all(8.0),
          child: ListTile(
            leading: const Icon(Icons.monetization_on, color: Colors.green),
            title: Text(
              '${NumberFormat("#,##0.00", "fr_DZ").format(newSal)} DA',
            ),
            subtitle: Text(
              'Ancien: ${NumberFormat("#,##0.00", "fr_DZ").format(oldSal)} DA\nDate: ${DateFormat('dd/MM/yyyy').format(date)}\nRaison: $reason',
            ),
            isThreeLine: true,
          ),
        );
      },
    );
  }

  Widget _buildLeaveHistory() {
    if (_leaveRequests.isEmpty) {
      return const Center(child: Text('Aucun historique de congé.'));
    }
    return ListView.builder(
      itemCount: _leaveRequests.length,
      itemBuilder: (context, index) {
        final item = _leaveRequests[index];
        final start = DateTime.parse(item['startDate']);
        final end = DateTime.parse(item['endDate']);
        final type = item['type'];
        final status = item['status'];
        final isPaid = item['isPaid'] == 1;

        return Card(
          margin: const EdgeInsets.all(8.0),
          child: ListTile(
            leading: Icon(
              Icons.beach_access,
              color: status == 'Approved' ? Colors.green : Colors.orange,
            ),
            title: Text('$type (${isPaid ? "Payé" : "Non Payé"})'),
            subtitle: Text(
              'Du ${DateFormat('dd/MM/yyyy').format(start)} au ${DateFormat('dd/MM/yyyy').format(end)}\nStatut: $status',
            ),
            trailing: Text('${end.difference(start).inDays + 1} jours'),
          ),
        );
      },
    );
  }

  Widget _buildMovementsHistory() {
    final filteredEvents = _movements.where((e) {
      if (_selectedEventType != null && e.type != _selectedEventType) {
        return false;
      }
      if (_selectedDateRange != null) {
        if (e.date.isBefore(_selectedDateRange!.start) ||
            e.date.isAfter(_selectedDateRange!.end)) {
          return false;
        }
      }
      return true;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: Row(
            children: [
              Expanded(
                child: DropdownButton<EventType>(
                  isExpanded: true,
                  hint: const Text('Filtrer par Type'),
                  value: _selectedEventType,
                  onChanged: (val) => setState(() => _selectedEventType = val),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Tous')),
                    ...EventType.values.map(
                      (e) => DropdownMenuItem(
                        value: e,
                        child: Text(e.toString().split('.').last.toUpperCase()),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.date_range),
                onPressed: () async {
                  final picked = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) {
                    setState(() => _selectedDateRange = picked);
                  }
                },
              ),
              IconButton(
                icon: Icon(_isGridView ? Icons.list : Icons.grid_view),
                onPressed: () => setState(() => _isGridView = !_isGridView),
              ),
            ],
          ),
        ),
        Expanded(
          child: _isGridView
              ? GridView.builder(
                  padding: const EdgeInsets.all(8.0),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 1.5,
                  ),
                  itemCount: filteredEvents.length,
                  itemBuilder: (context, index) =>
                      _buildEventCard(filteredEvents[index]),
                )
              : ListView.builder(
                  itemCount: filteredEvents.length,
                  itemBuilder: (context, index) =>
                      _buildEventCard(filteredEvents[index]),
                ),
        ),
      ],
    );
  }

  Widget _buildEventCard(Event event) {
    return Card(
      margin: const EdgeInsets.all(4.0),
      child: ListTile(
        leading: Icon(_getIconForEvent(event.type)),
        title: Text(event.type.toString().split('.').last.toUpperCase()),
        subtitle: Text(
          '${DateFormat('dd/MM/yyyy').format(event.date)}\n${event.comment ?? ""}',
        ),
        trailing: Text('${event.value}'),
        isThreeLine: true,
      ),
    );
  }

  IconData _getIconForEvent(EventType type) {
    switch (type) {
      case EventType.absence:
        return Icons.cancel;
      case EventType.retard:
        return Icons.timer;
      case EventType.heureSup:
        return Icons.access_time;
      case EventType.pret:
        return Icons.money_off;
      case EventType.modificationSolde:
        return Icons.edit_note;
      default:
        return Icons.event;
    }
  }
}
