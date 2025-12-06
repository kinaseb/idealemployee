import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../database/database_helper.dart';
import '../providers/employee_provider.dart';

class ValidationsScreen extends StatefulWidget {
  const ValidationsScreen({super.key});

  @override
  State<ValidationsScreen> createState() => _ValidationsScreenState();
}

class _ValidationsScreenState extends State<ValidationsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;
  List<Map<String, dynamic>> _pendingLeaves = [];
  List<Map<String, dynamic>> _pendingLoans = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchData();
    });
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    final provider = Provider.of<EmployeeProvider>(context, listen: false);
    await provider.fetchEmployees(); // Ensure employees are loaded

    // Fetch all leaves and filter for pending
    // Note: This is inefficient for large DBs, but fine for now.
    // Ideally, add getPendingLeaves() to DatabaseHelper
    List<Map<String, dynamic>> allLeaves = [];
    List<Map<String, dynamic>> allLoans = [];

    for (var emp in provider.employees) {
      final leaves = await DatabaseHelper.instance.getLeaveRequests(emp.id!);
      for (var l in leaves) {
        if (l['status'] == 'Pending') {
          allLeaves.add({...l, 'employeeName': emp.firstName});
        }
      }

      final loans = await DatabaseHelper.instance.getLoans(emp.id!);
      for (var l in loans) {
        // Assuming loans don't have a 'status' field in the same way,
        // but let's assume we want to see all active loans or add a status later.
        // For now, let's just show recent loans or check if we added a status field.
        // Checking Loan model... it has startDate, amount, monthlyAmount, reason.
        // It doesn't seem to have a 'status' like Pending/Approved.
        // So maybe we just list them all or skip for now if not implemented.
        // Let's assume we want to validate NEW loans.
        // Since we don't have a status, I'll skip loans for now or just show all.
        // Let's show all for demonstration.
        allLoans.add({...l, 'employeeName': emp.firstName});
      }
    }

    if (mounted) {
      setState(() {
        _pendingLeaves = allLeaves;
        _pendingLoans = allLoans;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          'Validations',
          style: GoogleFonts.poppins(
            color: Colors.black,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFF1E88E5),
          unselectedLabelColor: Colors.grey,
          indicatorColor: const Color(0xFF1E88E5),
          labelStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600),
          tabs: const [
            Tab(text: 'Congés'),
            Tab(text: 'Prêts'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [_buildLeavesList(), _buildLoansList()],
            ),
    );
  }

  Widget _buildLeavesList() {
    if (_pendingLeaves.isEmpty) {
      return Center(
        child: Text(
          'Aucune demande de congé en attente.',
          style: GoogleFonts.poppins(color: Colors.grey),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _pendingLeaves.length,
      itemBuilder: (context, index) {
        final item = _pendingLeaves[index];
        return _buildValidationCard(
          title: '${item['employeeName']} - ${item['type']}',
          subtitle:
              'Du ${DateFormat('dd/MM').format(DateTime.parse(item['startDate']))} au ${DateFormat('dd/MM').format(DateTime.parse(item['endDate']))}',
          onValidate: () => _handleLeaveAction(item['id'], 'Approved'),
          onRefuse: () => _handleLeaveAction(item['id'], 'Rejected'),
        );
      },
    );
  }

  Widget _buildLoansList() {
    if (_pendingLoans.isEmpty) {
      return Center(
        child: Text(
          'Aucun prêt.',
          style: GoogleFonts.poppins(color: Colors.grey),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _pendingLoans.length,
      itemBuilder: (context, index) {
        final item = _pendingLoans[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          elevation: 0,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${item['employeeName']} - Prêt',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Montant: ${item['amount']} DA\nMensualité: ${item['monthlyAmount']} DA',
                  style: GoogleFonts.poppins(color: Colors.grey.shade700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Raison: ${item['reason']}',
                  style: GoogleFonts.poppins(
                    color: Colors.grey.shade500,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildValidationCard({
    required String title,
    required String subtitle,
    required VoidCallback onValidate,
    required VoidCallback onRefuse,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: GoogleFonts.poppins(color: Colors.grey.shade700),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: onValidate,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4CAF50), // Green
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text('Valider', style: GoogleFonts.poppins()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: onRefuse,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE53935), // Red
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text('Refuser', style: GoogleFonts.poppins()),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleLeaveAction(int id, String status) async {
    await DatabaseHelper.instance.updateLeaveRequestStatus(id, status);
    _fetchData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Demande ${status == 'Approved' ? 'validée' : 'refusée'}',
          ),
        ),
      );
    }
  }
}
