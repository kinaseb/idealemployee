import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import '../providers/employee_provider.dart';
import '../models/employee.dart';

class MessageComposeScreen extends StatefulWidget {
  const MessageComposeScreen({super.key});

  @override
  State<MessageComposeScreen> createState() => _MessageComposeScreenState();
}

class _MessageComposeScreenState extends State<MessageComposeScreen> {
  final TextEditingController _messageController = TextEditingController();
  final Set<int> _selectedEmployees = {};
  String _searchQuery = '';

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  void _toggleSelection(int id) {
    setState(() {
      if (_selectedEmployees.contains(id)) {
        _selectedEmployees.remove(id);
      } else {
        _selectedEmployees.add(id);
      }
    });
  }

  void _toggleSelectAll(List<Employee> employees) {
    setState(() {
      if (_selectedEmployees.length == employees.length) {
        _selectedEmployees.clear();
      } else {
        _selectedEmployees.addAll(employees.map((e) => e.id!));
      }
    });
  }

  Future<void> _sendSMS(List<Employee> recipients) async {
    final phones = recipients
        .map((e) => e.phone1)
        .where((p) => p != null && p.isNotEmpty)
        .join(',');

    if (phones.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aucun numéro de téléphone disponible')),
      );
      return;
    }

    final msg = Uri.encodeComponent(_messageController.text);
    final uri = Uri.parse('sms:$phones?body=$msg');

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      final uriFallback = Uri.parse('sms:$phones');
      if (await canLaunchUrl(uriFallback)) {
        await launchUrl(uriFallback);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Impossible d\'ouvrir l\'application SMS'),
            ),
          );
        }
      }
    }
  }

  Future<void> _sendWhatsApp(Employee recipient) async {
    if (recipient.phone1 == null || recipient.phone1!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Numéro de téléphone manquant')),
      );
      return;
    }

    final msg = Uri.encodeComponent(_messageController.text);
    final uri = Uri.parse('https://wa.me/${recipient.phone1}?text=$msg');

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible d\'ouvrir WhatsApp')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          'Nouveau Message',
          style: GoogleFonts.poppins(
            color: Colors.black,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Message Input Section
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
              ),
              child: TextField(
                controller: _messageController,
                style: const TextStyle(color: Colors.black),
                decoration: const InputDecoration(
                  hintText: 'Rédigez votre message ici...',
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
                maxLines: 4,
              ),
            ),

            // Search and Filter
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Rechercher un destinataire...',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Colors.grey.shade100,
                  contentPadding: const EdgeInsets.symmetric(vertical: 0),
                ),
                onChanged: (val) => setState(() => _searchQuery = val),
              ),
            ),

            // Employee List
            Expanded(
              child: Consumer<EmployeeProvider>(
                builder: (context, provider, child) {
                  final employees = provider.employees.where((e) {
                    final query = _searchQuery.toLowerCase();
                    return e.firstName.toLowerCase().contains(query) ||
                        e.lastName.toLowerCase().contains(query);
                  }).toList();

                  if (employees.isEmpty) {
                    return Center(
                      child: Text(
                        'Aucun employé trouvé.',
                        style: GoogleFonts.poppins(color: Colors.grey),
                      ),
                    );
                  }

                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Destinataires (${_selectedEmployees.length})',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF1A237E),
                              ),
                            ),
                            TextButton(
                              onPressed: () => _toggleSelectAll(employees),
                              child: Text(
                                _selectedEmployees.length == employees.length
                                    ? 'Tout désélectionner'
                                    : 'Tout sélectionner',
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView.separated(
                          itemCount: employees.length,
                          separatorBuilder: (context, index) =>
                              const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final employee = employees[index];
                            final isSelected = _selectedEmployees.contains(
                              employee.id,
                            );

                            return CheckboxListTile(
                              value: isSelected,
                              onChanged: (_) => _toggleSelection(employee.id!),
                              secondary: CircleAvatar(
                                backgroundImage: employee.photoPath != null
                                    ? FileImage(File(employee.photoPath!))
                                    : null,
                                child: employee.photoPath == null
                                    ? Text(employee.firstName[0])
                                    : null,
                              ),
                              title: Text(
                                '${employee.firstName} ${employee.lastName}',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              subtitle: Text(
                                employee.position ?? 'Employé',
                                style: GoogleFonts.poppins(fontSize: 12),
                              ),
                              activeColor: const Color(0xFF1A237E),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),

            // Action Buttons
            SafeArea(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, -5),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _selectedEmployees.isEmpty
                            ? null
                            : () {
                                final provider = Provider.of<EmployeeProvider>(
                                  context,
                                  listen: false,
                                );
                                final recipients = provider.employees
                                    .where(
                                      (e) => _selectedEmployees.contains(e.id),
                                    )
                                    .toList();
                                _sendSMS(recipients);
                              },
                        icon: const Icon(Icons.sms),
                        label: const Text('SMS'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (_selectedEmployees.length == 1) ...[
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            final provider = Provider.of<EmployeeProvider>(
                              context,
                              listen: false,
                            );
                            final recipient = provider.employees.firstWhere(
                              (e) => e.id == _selectedEmployees.first,
                            );
                            _sendWhatsApp(recipient);
                          },
                          icon: const Icon(Icons.chat),
                          label: const Text('WhatsApp'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _messageController.text.isEmpty
                            ? null
                            : () => Share.share(_messageController.text),
                        icon: const Icon(Icons.share),
                        label: const Text('Partager'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.grey.shade800,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
