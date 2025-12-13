import 'package:flutter/material.dart';
import 'package:ideal_employee/models/calc/client.dart';
import 'package:ideal_employee/models/calc/contact.dart';
import 'package:ideal_employee/database/database_helper.dart';
import 'package:ideal_employee/screens/calc/articles_page.dart';

import 'package:url_launcher/url_launcher.dart';

class ClientDetailScreen extends StatefulWidget {
  final Client client;

  const ClientDetailScreen({super.key, required this.client});

  @override
  State<ClientDetailScreen> createState() => _ClientDetailScreenState();
}

class _ClientDetailScreenState extends State<ClientDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Contact> _contacts = [];
  bool _isLoadingContacts = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      setState(() {});
    });
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    setState(() => _isLoadingContacts = true);
    final data = await DatabaseHelper().getContactsByClient(widget.client.id!);
    setState(() {
      _contacts = data.map((e) => Contact.fromMap(e)).toList();
      _isLoadingContacts = false;
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _showContactForm([Contact? contact]) async {
    final nameController = TextEditingController(text: contact?.name);
    final roleController = TextEditingController(text: contact?.role);
    final emailController = TextEditingController(text: contact?.email);
    final phoneController = TextEditingController(text: contact?.phone);

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(contact == null ? 'Nouveau Contact' : 'Modifier Contact'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Nom *'),
              ),
              TextField(
                controller: roleController,
                decoration: const InputDecoration(
                  labelText: 'Rôle (ex: Comptable)',
                ),
              ),
              TextField(
                controller: emailController,
                decoration: const InputDecoration(labelText: 'Email'),
                keyboardType: TextInputType.emailAddress,
              ),
              TextField(
                controller: phoneController,
                decoration: const InputDecoration(labelText: 'Téléphone'),
                keyboardType: TextInputType.phone,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (nameController.text.isEmpty) return;

              final newContact = Contact(
                id: contact?.id,
                clientId: widget.client.id!,
                name: nameController.text,
                role: roleController.text,
                email: emailController.text,
                phone: phoneController.text,
              );

              if (contact == null) {
                await DatabaseHelper().insertContact(newContact.toMap());
              } else {
                await DatabaseHelper().updateContact(newContact.toMap());
              }

              if (mounted) {
                Navigator.pop(context);
                _loadContacts();
              }
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteContact(Contact contact) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmer la suppression'),
        content: Text('Voulez-vous vraiment supprimer ${contact.name} ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await DatabaseHelper().deleteContact(contact.id!);
      _loadContacts();
    }
  }

  Future<void> _makePhoneCall(String phoneNumber) async {
    final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    }
  }

  Future<void> _sendEmail(String email) async {
    final Uri launchUri = Uri(scheme: 'mailto', path: email);
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.client.name),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Articles', icon: Icon(Icons.article)),
            Tab(text: 'Contacts', icon: Icon(Icons.contacts)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Articles Tab
          ArticlesPage(client: widget.client, isEmbedded: true),

          // Contacts Tab
          _buildContactsTab(),
        ],
      ),
      floatingActionButton: _tabController.index == 1
          ? FloatingActionButton(
              onPressed: () => _showContactForm(),
              child: const Icon(Icons.add),
            )
          : null, // Let ArticlesPage handle its own FAB if needed, or handle it here
    );
  }

  Widget _buildContactsTab() {
    if (_isLoadingContacts) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_contacts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.contacts_outlined, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            const Text('Aucun contact enregistré'),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => _showContactForm(),
              icon: const Icon(Icons.add),
              label: const Text('Ajouter un contact'),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: _contacts.length,
      itemBuilder: (context, index) {
        final contact = _contacts[index];
        return Card(
          child: ListTile(
            leading: CircleAvatar(child: Text(contact.name[0].toUpperCase())),
            title: Text(contact.name),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (contact.role != null && contact.role!.isNotEmpty)
                  Text(
                    contact.role!,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                if (contact.email != null && contact.email!.isNotEmpty)
                  GestureDetector(
                    onTap: () => _sendEmail(contact.email!),
                    child: Row(
                      children: [
                        const Icon(Icons.email, size: 14, color: Colors.blue),
                        const SizedBox(width: 4),
                        Text(
                          contact.email!,
                          style: const TextStyle(color: Colors.blue),
                        ),
                      ],
                    ),
                  ),
                if (contact.phone != null && contact.phone!.isNotEmpty)
                  GestureDetector(
                    onTap: () => _makePhoneCall(contact.phone!),
                    child: Row(
                      children: [
                        const Icon(Icons.phone, size: 14, color: Colors.green),
                        const SizedBox(width: 4),
                        Text(
                          contact.phone!,
                          style: const TextStyle(color: Colors.green),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            isThreeLine: true,
            trailing: PopupMenuButton(
              itemBuilder: (context) => [
                const PopupMenuItem(value: 'edit', child: Text('Modifier')),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text('Supprimer', style: TextStyle(color: Colors.red)),
                ),
              ],
              onSelected: (value) {
                if (value == 'edit') {
                  _showContactForm(contact);
                } else if (value == 'delete') {
                  _deleteContact(contact);
                }
              },
            ),
          ),
        );
      },
    );
  }
}
