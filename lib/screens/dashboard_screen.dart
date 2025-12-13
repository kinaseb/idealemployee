import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/event.dart';
import '../models/employee.dart';
import '../providers/employee_provider.dart';
import '../database/database_helper.dart';
import 'employee_detail_screen.dart';
// Removed seeder import

import '../widgets/export_configuration_dialog.dart';
import 'calc/calculator_host_page.dart';
import 'calc/clients_page.dart';
import 'calc/stock/stock_dashboard_page.dart';
import 'calc/machines_page.dart';
import 'calc/supports_page.dart';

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

  Future<void> _handleStatusChange(
    Employee employee,
    String targetListTitle,
  ) async {
    final today = DateTime.now();
    final dateStr = today.toIso8601String();

    try {
      // Determine target status based on list title
      // Titles are passed as 'Présents', 'Absents', 'En Congé'

      if (targetListTitle.startsWith('Absents')) {
        // Move to Absent -> Create Absence Event
        await DatabaseHelper.instance.addEvent({
          'employeeId': employee.id,
          'type': EventType.absence.index,
          'date': dateStr,
          'value': 1.0, // Default to 1 day
          'comment': 'Absence signalée via Dashboard (Drag & Drop)',
        });
      } else if (targetListTitle.startsWith('Présents')) {
        // Move to Present -> Remove any Absence/Leave for today
        final events = await DatabaseHelper.instance.getEvents(employee.id!);
        for (var e in events) {
          final eventDate = DateTime.parse(e['date']);
          // Check if event is today
          final eventDay = DateTime(
            eventDate.year,
            eventDate.month,
            eventDate.day,
          );
          final todayDay = DateTime(today.year, today.month, today.day);

          if (eventDay.isAtSameMomentAs(todayDay)) {
            await DatabaseHelper.instance.deleteEvent(e['id']);
          }
        }
      } else if (targetListTitle.startsWith('En Congé')) {
        // Move to Leave -> Create Leave Event (1 day default)
        await DatabaseHelper.instance.addEvent({
          'employeeId': employee.id,
          'type': EventType.conge.index,
          'date': dateStr,
          'value': 1.0, // Default to 1 day
          'comment': 'Congé signalé via Dashboard (Drag & Drop)',
        });
      }

      // Refresh UI
      await _fetchDailyStatus();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Statut de ${employee.firstName} mis à jour')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Erreur: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          'Tableau de Bord RH',
          style: GoogleFonts.poppins(
            color: Colors.black,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.black),
            onPressed: _fetchDailyStatus,
          ),
          IconButton(
            icon: const Icon(Icons.calculate, color: Colors.black),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CalculatorHostPage()),
              );
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: Colors.black),
            color: Colors.white, // Fix background color
            surfaceTintColor: Colors.white, // Fix surface tint
            onSelected: (value) {
              if (value == 'export') {
                showDialog(
                  context: context,
                  builder: (_) => const ExportConfigurationDialog(),
                );
              }
            },
            itemBuilder: (BuildContext context) {
              return [
                PopupMenuItem<String>(
                  value: 'export',
                  child: Row(
                    children: [
                      const Icon(Icons.ios_share, color: Colors.blue),
                      const SizedBox(width: 8),
                      Text(
                        'Exporter / Partager',
                        style: GoogleFonts.poppins(color: Colors.black87),
                      ),
                    ],
                  ),
                ),
              ];
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Summary Cards Row
                  Row(
                    children: [
                      Expanded(
                        child: _buildSummaryCard(
                          'Présents',
                          _presentEmployees.length,
                          Colors.blue.shade50,
                          Colors.blue,
                          Icons.check_circle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildSummaryCard(
                          'Absents',
                          _absentEmployees.length,
                          Colors.red.shade50,
                          Colors.red,
                          Icons.cancel,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildSummaryCard(
                          'Retards',
                          0, // Placeholder
                          Colors.orange.shade50,
                          Colors.orange,
                          Icons.access_time,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Production Tools Section
                  Text(
                    'Outils de Production',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 3,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.0,
                    children: [
                      _buildToolCard(
                        'Calculateurs',
                        Icons.calculate,
                        Colors.purple,
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                const CalculatorHostPage(initialIndex: 1),
                          ),
                        ),
                      ),
                      _buildToolCard(
                        'Commandes',
                        Icons.shopping_cart,
                        Colors.blue,
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                const CalculatorHostPage(initialIndex: 0),
                          ),
                        ),
                      ),
                      _buildToolCard(
                        'Clients',
                        Icons.people,
                        Colors.green,
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ClientsPage(),
                          ),
                        ),
                      ),
                      _buildToolCard(
                        'Stocks',
                        Icons.inventory,
                        Colors.orange,
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const StockDashboardPage(),
                          ),
                        ),
                      ),
                      _buildToolCard(
                        'Machines',
                        Icons.precision_manufacturing,
                        Colors.teal,
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const MachinesPage(),
                          ),
                        ),
                      ),
                      _buildToolCard(
                        'Supports',
                        Icons.layers,
                        Colors.brown,
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SupportsPage(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Chart Section
                  Text(
                    'Statistiques de Présence',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    height: 300,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade200),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withOpacity(0.05),
                          spreadRadius: 2,
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: PieChart(
                            PieChartData(
                              sectionsSpace: 2,
                              centerSpaceRadius: 40,
                              sections: [
                                PieChartSectionData(
                                  color: Colors.blue,
                                  value: _presentEmployees.length.toDouble(),
                                  title: '${_presentEmployees.length}',
                                  radius: 50,
                                  titleStyle: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                PieChartSectionData(
                                  color: Colors.red,
                                  value: _absentEmployees.length.toDouble(),
                                  title: '${_absentEmployees.length}',
                                  radius: 50,
                                  titleStyle: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                PieChartSectionData(
                                  color: Colors.orange,
                                  value: _onLeaveEmployees.length.toDouble(),
                                  title: '${_onLeaveEmployees.length}',
                                  radius: 50,
                                  titleStyle: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildLegendItem('Présents', Colors.blue),
                            const SizedBox(height: 8),
                            _buildLegendItem('Absents', Colors.red),
                            const SizedBox(height: 8),
                            _buildLegendItem('En Congé', Colors.orange),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),
                  // Employee Lists (Expandable)
                  _buildExpandableList(
                    'Présents',
                    _presentEmployees,
                    Colors.blue,
                  ),
                  const SizedBox(height: 12),
                  _buildExpandableList('Absents', _absentEmployees, Colors.red),
                  const SizedBox(height: 12),
                  _buildExpandableList(
                    'En Congé',
                    _onLeaveEmployees,
                    Colors.orange,
                  ),
                  const SizedBox(height: 80),
                ],
              ),
            ),
    );
  }

  Widget _buildToolCard(
    String title,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade100),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLegendItem(String title, Color color) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: Colors.grey.shade700,
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryCard(
    String title,
    int count,
    Color bgColor,
    Color iconColor,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, size: 24, color: iconColor),
          const SizedBox(height: 8),
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            count.toString(),
            style: GoogleFonts.poppins(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.black,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpandableList(
    String title,
    List<Employee> employees,
    Color color,
  ) {
    return DragTarget<Employee>(
      onWillAccept: (data) => true,
      onAccept: (employee) => _handleStatusChange(employee, title),
      builder: (context, candidateData, rejectedData) {
        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          child: ExpansionTile(
            title: Text(
              '$title (${employees.length})',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: Colors.amber,
                fontSize: 16,
              ),
            ),
            leading: CircleAvatar(
              backgroundColor: color.withOpacity(0.1),
              child: Icon(Icons.circle, color: color, size: 12),
            ),
            children: [
              if (employees.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Text(
                    'Aucun employé.',
                    style: GoogleFonts.poppins(color: Colors.grey),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: employees.map((employee) {
                      return LongPressDraggable<Employee>(
                        data: employee,
                        feedback: Material(
                          elevation: 4,
                          borderRadius: BorderRadius.circular(28),
                          child: CircleAvatar(
                            radius: 28,
                            backgroundImage: employee.photoPath != null
                                ? FileImage(File(employee.photoPath!))
                                : null,
                            child: employee.photoPath == null
                                ? Text(
                                    employee.firstName[0],
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  )
                                : null,
                            backgroundColor: color.withOpacity(0.8),
                          ),
                        ),
                        child: InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    EmployeeDetailScreen(employee: employee),
                              ),
                            ).then((_) => _fetchDailyStatus());
                          },
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Hero(
                                tag: 'emp_${employee.id}',
                                child: CircleAvatar(
                                  radius: 28,
                                  backgroundImage: employee.photoPath != null
                                      ? FileImage(File(employee.photoPath!))
                                      : null,
                                  child: employee.photoPath == null
                                      ? Text(
                                          employee.firstName[0],
                                          style: GoogleFonts.poppins(
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        )
                                      : null,
                                  backgroundColor: color.withOpacity(0.8),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                employee.firstName,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
