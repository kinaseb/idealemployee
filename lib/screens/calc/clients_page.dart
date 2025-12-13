import 'dart:async';
import 'package:flutter/material.dart';
import 'package:ideal_employee/models/calc/client.dart';
import 'package:ideal_employee/database/database_helper.dart';
import 'package:ideal_employee/services/supabase_service.dart';
import 'package:ideal_employee/services/sync_service.dart';
import 'package:ideal_employee/services/trash_service.dart';
import 'package:ideal_employee/widgets/avatar_image.dart';
import 'package:ideal_employee/widgets/delete_confirmation_dialog.dart';
import 'client_form_page.dart';

import 'client_detail_screen.dart';

class ClientsPage extends StatefulWidget {
  const ClientsPage({super.key});

  @override
  State<ClientsPage> createState() => _ClientsPageState();
}

class _ClientsPageState extends State<ClientsPage> {
  late Future<List<Client>> _clientsFuture;

  List<Client> _allClients = [];
  List<Client> _filteredClients = [];
  final TextEditingController _searchController = TextEditingController();

  StreamSubscription? _syncSubscription;

  @override
  void initState() {
    super.initState();
    _refreshClients();
    _searchController.addListener(_filterClients);

    // Listen for realtime updates
    _syncSubscription = SyncService().onChange.listen((_) {
      if (mounted) {
        _refreshClients();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _syncSubscription?.cancel();
    super.dispose();
  }

  void _refreshClients() {
    setState(() {
      _clientsFuture = DatabaseHelper().getClients().then((data) {
        final clients = data.map((e) => Client.fromMap(e)).toList();
        _allClients = clients;
        _filterClients();
        return clients;
      });
    });
  }

  void _filterClients() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredClients = _allClients;
      } else {
        _filteredClients = _allClients.where((client) {
          return client.name.toLowerCase().contains(query) ||
              (client.contactInfo?.toLowerCase().contains(query) ?? false);
        }).toList();
      }
    });
  }

  Future<void> _deleteClient(Client client) async {
    try {
      // Count related items
      final db = DatabaseHelper();
      final articleCount = await db.countArticlesByClient(client.id!);

      // Show confirmation dialog
      final confirmed = await DeleteConfirmationDialog.show(
        context,
        entityType: 'client',
        entityName: client.name,
        relatedItems: {
          if (articleCount > 0)
            'article${articleCount > 1 ? 's' : ''}': articleCount,
        },
      );

      if (confirmed == true && mounted) {
        try {
          // Move to trash (soft delete) instead of hard delete
          await TrashService().moveToTrash(
            entityType: 'client',
            entityId: client.id!,
            entityData: client.toMap(),
            relatedData: {'articleCount': articleCount},
          );

          // Also delete from Supabase
          await SupabaseService().deleteClient(client.id!);

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('✓ Client déplacé vers la corbeille'),
                backgroundColor: Colors.green,
                duration: Duration(seconds: 2),
              ),
            );
            _refreshClients();
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('❌ Erreur: $e'),
                backgroundColor: Colors.red,
                duration: const Duration(seconds: 4),
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop(); // Close loading if open
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Erreur lors de la suppression: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Clients'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search clients...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
        ),
      ),
      body: FutureBuilder<List<Client>>(
        future: _clientsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          if (_filteredClients.isEmpty) {
            return const Center(child: Text('No clients found.'));
          }

          return ListView.builder(
            itemCount: _filteredClients.length,
            itemBuilder: (context, index) {
              final client = _filteredClients[index];
              return Card(
                child: ListTile(
                  leading: AvatarImage(
                    imagePath: client.logoPath,
                    fallbackText: client.name,
                  ),
                  title: Text(
                    client.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: FutureBuilder<int>(
                    future: DatabaseHelper().countArticlesByClient(client.id!),
                    builder: (context, snapshot) {
                      final articleCount = snapshot.data ?? 0;
                      return FutureBuilder<int>(
                        future: SupabaseService().countOrdersByClient(
                          client.id!,
                        ),
                        builder: (context, orderSnapshot) {
                          final orderCount = orderSnapshot.data ?? 0;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (client.contactInfo != null &&
                                  client.contactInfo!.isNotEmpty)
                                Text(client.contactInfo!),
                              Row(
                                children: [
                                  Icon(
                                    Icons.article,
                                    size: 14,
                                    color: Colors.blue[700],
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '$articleCount',
                                    style: TextStyle(
                                      color: Colors.blue[700],
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Icon(
                                    Icons.shopping_cart,
                                    size: 14,
                                    color: Colors.orange[700],
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '$orderCount cmd',
                                    style: TextStyle(
                                      color: Colors.orange[700],
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                  isThreeLine: true,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            ClientDetailScreen(client: client),
                      ),
                    );
                  },
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit, color: Colors.blue),
                        onPressed: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  ClientFormPage(client: client),
                            ),
                          );
                          _refreshClients();
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => _deleteClient(client),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const ClientFormPage()),
          );
          _refreshClients();
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
