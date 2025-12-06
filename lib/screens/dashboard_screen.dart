import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/event.dart';
import '../models/employee.dart';
import '../providers/employee_provider.dart';
import '../database/database_helper.dart';
import 'employee_detail_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<Employee> _presentEmployees = [];
  List<Employee> _absentEmployees = [];
  List<Employee> _onLeaveEmployees = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchDailyStatus();
    });
  }

  Future<void> _fetchDailyStatus() async {
    setState(() => _isLoading = true);
    final provider = Provider.of<EmployeeProvider>(context, listen: false);
    await provider.fetchEmployees();
    final allEmployees = provider.employees.where((e) => e.isActive).toList();

    List<Employee> present = [];
    List<Employee> absent = [];
    List<Employee> onLeave = [];

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    for (var emp in allEmployees) {
      // Check Events for Today
      final events = await DatabaseHelper.instance.getEvents(emp.id!);
      bool isAbsent = false;
      bool isOnLeaveEvent = false;

      for (var e in events) {
        final eventDate = DateTime.parse(e['date']);
        final eventDay = DateTime(
          eventDate.year,
          eventDate.month,
          eventDate.day,
        );
        if (eventDay.isAtSameMomentAs(today)) {
          final type = EventType.values[e['type']];
          if (type == EventType.absence) isAbsent = true;
          if (type == EventType.conge) isOnLeaveEvent = true;
        }
      }

      // Check Leave Requests (if not already found in events)
      bool isOnLeaveRequest = false;
      if (!isOnLeaveEvent) {
        final leaves = await DatabaseHelper.instance.getLeaveRequests(emp.id!);
        for (var l in leaves) {
          final startDate = DateTime.parse(l['startDate']);
          final endDate = DateTime.parse(l['endDate']);
          final startDay = DateTime(
            startDate.year,
            startDate.month,
            startDate.day,
          );
          final endDay = DateTime(endDate.year, endDate.month, endDate.day);

          if ((today.isAfter(startDay) || today.isAtSameMomentAs(startDay)) &&
              (today.isBefore(endDay) || today.isAtSameMomentAs(endDay))) {
            isOnLeaveRequest = true;
            break;
          }
        }
      }

      if (isAbsent) {
        absent.add(emp);
      } else if (isOnLeaveEvent || isOnLeaveRequest) {
        onLeave.add(emp);
      } else {
        present.add(emp);
      }
    }

    if (mounted) {
      setState(() {
        _presentEmployees = present;
        _absentEmployees = absent;
        _onLeaveEmployees = onLeave;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: 100.0,
              floating: false,
              pinned: true,
              backgroundColor: const Color(0xFF1A237E),
              flexibleSpace: FlexibleSpaceBar(
                title: const Text(
                  'Tableau de Bord',
                  style: TextStyle(color: Colors.white, fontSize: 18),
                ),
                background: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF1A237E), Color(0xFF3949AB)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                ),
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.refresh, color: Colors.white),
                  onPressed: _fetchDailyStatus,
                ),
              ],
            ),
            if (_isLoading)
              const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()),
              )
            else
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Aujourd\'hui: ${DateFormat('dd MMMM yyyy', 'fr_FR').format(DateTime.now())}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF263238),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildEmployeeCategoryCard(
                        'Présents',
                        _presentEmployees,
                        Colors.green,
                        Icons.check_circle_outline,
                        initiallyExpanded: true,
                      ),
                      const SizedBox(height: 12),
                      _buildEmployeeCategoryCard(
                        'Absents',
                        _absentEmployees,
                        Colors.red,
                        Icons.cancel_outlined,
                      ),
                      const SizedBox(height: 12),
                      _buildEmployeeCategoryCard(
                        'En Congé',
                        _onLeaveEmployees,
                        Colors.orange,
                        Icons.beach_access,
                      ),
                      const SizedBox(height: 80),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmployeeCategoryCard(
    String title,
    List<Employee> employees,
    Color color,
    IconData icon, {
    bool initiallyExpanded = false,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        leading: CircleAvatar(
          backgroundColor: color.withOpacity(0.1),
          child: Icon(icon, color: color),
        ),
        title: Text(
          '$title (${employees.length})',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: color.withOpacity(0.8), // Slightly darker for text
            fontSize: 16,
          ),
        ),
        children: [
          if (employees.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Text('Aucun employé dans cette catégorie.'),
            )
          else
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 100,
                  childAspectRatio: 0.8,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: employees.length,
                itemBuilder: (context, index) {
                  final employee = employees[index];
                  return InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              EmployeeDetailScreen(employee: employee),
                        ),
                      );
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Hero(
                          tag: 'emp_${employee.id}',
                          child: CircleAvatar(
                            radius: 30,
                            backgroundImage: employee.photoPath != null
                                ? FileImage(File(employee.photoPath!))
                                : null,
                            child: employee.photoPath == null
                                ? Text(
                                    employee.firstName[0],
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          employee.firstName,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
