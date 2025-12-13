import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';
import '../database/database_helper.dart';
import '../models/event.dart';
import '../models/employee.dart';
import 'event_form_screen.dart';
import '../widgets/history_grid.dart';

class GlobalHistoryScreen extends StatefulWidget {
  const GlobalHistoryScreen({super.key});

  @override
  State<GlobalHistoryScreen> createState() => _GlobalHistoryScreenState();
}

class _GlobalHistoryScreenState extends State<GlobalHistoryScreen> {
  List<Event> _events = [];
  Map<int, Employee> _employees = {};
  bool _isLoading = true;
  EventType? _filterType;
  bool _isGridView = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final db = DatabaseHelper.instance;

    // Fetch Events
    final eventsData = await db.getAllEvents();
    final events = eventsData.map((e) => Event.fromMap(e)).toList();

    // Fetch Employees (using Provider or DB directly)
    // Using DB directly to ensure we get everyone including inactive
    final employeesData = await (await db.database).query('Employee');
    final employees = employeesData.map((e) => Employee.fromMap(e)).toList();

    final employeeMap = {for (var e in employees) e.id!: e};

    if (mounted) {
      setState(() {
        _events = events;
        _employees = employeeMap;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredEvents = _filterType == null
        ? _events
        : _events.where((e) => e.type == _filterType).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Historique Global'),
        actions: [
          PopupMenuButton<EventType?>(
            icon: const Icon(Icons.filter_list),
            onSelected: (type) => setState(() => _filterType = type),
            itemBuilder: (context) => [
              const PopupMenuItem(value: null, child: Text('Tous')),
              ...EventType.values.map(
                (type) => PopupMenuItem(
                  value: type,
                  child: Text(type.toString().split('.').last.toUpperCase()),
                ),
              ),
            ],
          ),
          IconButton(
            icon: Icon(_isGridView ? Icons.list : Icons.grid_view),
            onPressed: () => setState(() => _isGridView = !_isGridView),
            tooltip: _isGridView ? 'Vue Liste' : 'Vue Grille',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : filteredEvents.isEmpty
          ? Center(
              child: Text(
                'Aucun historique trouvé.',
                style: GoogleFonts.poppins(color: Colors.grey),
              ),
            )
          : _isGridView
          ? HistoryGrid(events: filteredEvents, employees: _employees)
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: filteredEvents.length,
              itemBuilder: (context, index) {
                final event = filteredEvents[index];
                final employee = _employees[event.employeeId];

                if (employee == null) return const SizedBox.shrink();

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    onTap: () async {
                      if (employee != null) {
                        final result = await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => EventFormScreen(
                              employee: employee,
                              event: event,
                            ),
                          ),
                        );
                        if (result == true) _loadData();
                      }
                    },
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
                      '${employee.firstName} ${employee.lastName}',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _getEventTitle(event.type),
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w600,
                            // color: Colors.black87, // Removed hardcoded color
                          ),
                        ),
                        Text(
                          DateFormat('dd/MM/yyyy HH:mm').format(event.date),
                          style: GoogleFonts.poppins(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                        if (event.comment != null && event.comment!.isNotEmpty)
                          Text(
                            event.comment!,
                            style: GoogleFonts.poppins(
                              color: Colors.grey[600],
                              fontStyle: FontStyle.italic,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                    trailing: event.value > 0
                        ? Text(
                            '${event.value}',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          )
                        : null,
                  ),
                );
              },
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
        return Colors.green;
      case EventType.jourSup:
        return Colors.teal;
      case EventType.conge:
        return Colors.blue;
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
      default:
        return Icons.info;
    }
  }

  String _getEventTitle(EventType type) {
    return type.toString().split('.').last.toUpperCase();
  }
}
