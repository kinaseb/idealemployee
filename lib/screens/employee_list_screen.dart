import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import '../providers/employee_provider.dart';
import 'employee_form_screen.dart';
import 'employee_form_screen.dart';
import 'employee_detail_screen.dart';

import 'message_compose_screen.dart';

class EmployeeListScreen extends StatefulWidget {
  const EmployeeListScreen({super.key});

  @override
  State<EmployeeListScreen> createState() => _EmployeeListScreenState();
}

class _EmployeeListScreenState extends State<EmployeeListScreen> {
  bool _isSelectionMode = false;
  final Set<int> _selectedEmployees = {};

  void _toggleSelectionMode() {
    setState(() {
      _isSelectionMode = !_isSelectionMode;
      _selectedEmployees.clear();
    });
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

  Future<void> _makePhoneCall(String? phoneNumber) async {
    if (phoneNumber != null && phoneNumber.isNotEmpty) {
      final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
      await launchUrl(launchUri);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Numéro de téléphone non disponible')),
      );
    }
  }

  Future<void> _sendBroadcastMessage() async {
    if (_selectedEmployees.isEmpty) return;

    final provider = Provider.of<EmployeeProvider>(context, listen: false);
    final selectedList = provider.employees
        .where((e) => _selectedEmployees.contains(e.id))
        .toList();

    final messageController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Envoyer un message',
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Destinataires (${selectedList.length}):',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: selectedList.map((e) {
                  return Chip(
                    label: Text(
                      '${e.firstName} ${e.lastName}',
                      style: GoogleFonts.poppins(fontSize: 10),
                    ),
                    backgroundColor: Colors.grey.shade100,
                    padding: EdgeInsets.zero,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: messageController,
                decoration: const InputDecoration(
                  labelText: 'Message',
                  border: OutlineInputBorder(),
                  hintText: 'Votre message ici...',
                ),
                maxLines: 3,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          if (selectedList.length == 1 &&
              selectedList.first.phone1 != null) ...[
            IconButton(
              onPressed: () async {
                final phone = selectedList.first.phone1!;
                final msg = Uri.encodeComponent(messageController.text);
                final uri = Uri.parse('https://wa.me/$phone?text=$msg');
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                  if (context.mounted) Navigator.pop(context);
                } else {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Impossible d\'ouvrir WhatsApp'),
                      ),
                    );
                  }
                }
              },
              icon: const Icon(Icons.chat, color: Colors.green),
              tooltip: 'WhatsApp',
            ),
          ],
          IconButton(
            onPressed: () async {
              final phones = selectedList
                  .map((e) => e.phone1)
                  .where((p) => p != null && p.isNotEmpty)
                  .join(',');
              if (phones.isNotEmpty) {
                final msg = Uri.encodeComponent(messageController.text);
                final uri = Uri.parse('sms:$phones?body=$msg');
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri);
                  if (context.mounted) Navigator.pop(context);
                } else {
                  // Fallback for some devices
                  final uriFallback = Uri.parse('sms:$phones');
                  if (await canLaunchUrl(uriFallback)) {
                    await launchUrl(uriFallback);
                    if (context.mounted) Navigator.pop(context);
                  }
                }
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Aucun numéro de téléphone disponible'),
                  ),
                );
              }
            },
            icon: const Icon(Icons.sms, color: Colors.blue),
            tooltip: 'SMS',
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              if (messageController.text.isNotEmpty) {
                Share.share(messageController.text);
                _toggleSelectionMode();
              }
            },
            icon: const Icon(Icons.share),
            label: const Text('Partager'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          _isSelectionMode
              ? '${_selectedEmployees.length} sélectionné(s)'
              : 'Personnel',
          style: GoogleFonts.poppins(
            color: Colors.black,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        leading: _isSelectionMode
            ? IconButton(
                icon: const Icon(Icons.close, color: Colors.black),
                onPressed: _toggleSelectionMode,
              )
            : null,
        actions: [
          if (!_isSelectionMode)
            IconButton(
              icon: const Icon(
                Icons.message_outlined,
                color: Color(0xFF1A237E),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const MessageComposeScreen(),
                  ),
                );
              },
              tooltip: 'Nouveau Message',
            ),
          IconButton(
            icon: Icon(
              _isSelectionMode ? Icons.select_all : Icons.checklist,
              color: const Color(0xFF1A237E),
            ),
            onPressed: _toggleSelectionMode,
            tooltip: _isSelectionMode ? 'Tout sélectionner' : 'Sélectionner',
          ),
        ],
      ),
      body: Column(
        children: [
          if (!_isSelectionMode) ...[
            _buildSearchBar(context),
            _buildFilterChips(context),
          ],
          Expanded(
            child: Consumer<EmployeeProvider>(
              builder: (context, provider, child) {
                if (provider.isLoading) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (provider.employees.isEmpty) {
                  return Center(
                    child: Text(
                      'Aucun employé trouvé.',
                      style: GoogleFonts.poppins(color: Colors.grey),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: provider.employees.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1, indent: 70),
                  itemBuilder: (context, index) {
                    final employee = provider.employees[index];
                    final isSelected = _selectedEmployees.contains(employee.id);

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      leading: _isSelectionMode
                          ? Checkbox(
                              value: isSelected,
                              onChanged: (_) => _toggleSelection(employee.id!),
                            )
                          : Hero(
                              tag: 'list_emp_${employee.id}',
                              child: CircleAvatar(
                                radius: 24,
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
                                backgroundColor: const Color(0xFF1E88E5),
                              ),
                            ),
                      title: Text(
                        '${employee.firstName} ${employee.lastName}',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      subtitle: Text(
                        employee.position ?? 'Employé',
                        style: GoogleFonts.poppins(
                          color: Colors.grey,
                          fontSize: 13,
                        ),
                      ),
                      trailing: _isSelectionMode
                          ? null
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.phone,
                                    color: Colors.green,
                                  ),
                                  onPressed: () =>
                                      _makePhoneCall(employee.phone1),
                                ),
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: employee.isActive
                                        ? const Color(0xFF4CAF50)
                                        : Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                      onTap: () {
                        if (_isSelectionMode) {
                          _toggleSelection(employee.id!);
                        } else {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  EmployeeDetailScreen(employee: employee),
                            ),
                          );
                        }
                      },
                      onLongPress: () {
                        if (!_isSelectionMode) {
                          _toggleSelectionMode();
                          _toggleSelection(employee.id!);
                        }
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: _isSelectionMode
          ? FloatingActionButton.extended(
              onPressed: _sendBroadcastMessage,
              label: const Text('Envoyer Message'),
              icon: const Icon(Icons.send),
              backgroundColor: const Color(0xFF1A237E),
            )
          : FloatingActionButton(
              backgroundColor: const Color(0xFF1A237E),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const EmployeeFormScreen()),
                );
              },
              child: const Icon(Icons.add, color: Colors.white),
            ),
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
        ),
        child: TextField(
          decoration: InputDecoration(
            hintText: 'Rechercher un employé...',
            hintStyle: GoogleFonts.poppins(color: Colors.grey),
            prefixIcon: const Icon(Icons.search, color: Colors.grey),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
          ),
          onChanged: (value) {
            Provider.of<EmployeeProvider>(
              context,
              listen: false,
            ).setSearchQuery(value);
          },
        ),
      ),
    );
  }

  Widget _buildFilterChips(BuildContext context) {
    return Consumer<EmployeeProvider>(
      builder: (context, provider, _) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Row(
            children: ['Tous', 'Actifs', 'En Arrêt'].map((filter) {
              final isSelected = provider.filterStatus == filter;
              return Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: ChoiceChip(
                  label: Text(
                    filter,
                    style: GoogleFonts.poppins(
                      color: isSelected ? Colors.white : Colors.black87,
                      fontSize: 12,
                    ),
                  ),
                  selected: isSelected,
                  selectedColor: const Color(0xFF1A237E),
                  backgroundColor: Colors.grey.shade100,
                  onSelected: (selected) {
                    if (selected) {
                      provider.setFilterStatus(filter);
                    }
                  },
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }
}
