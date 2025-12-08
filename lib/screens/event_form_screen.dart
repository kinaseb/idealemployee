import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/employee.dart';
import '../models/event.dart';
import '../database/database_helper.dart';

class EventFormScreen extends StatefulWidget {
  final Employee employee;
  final Event? event; // Optional for editing

  const EventFormScreen({super.key, required this.employee, this.event});

  @override
  State<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends State<EventFormScreen> {
  final _formKey = GlobalKey<FormState>();
  EventType _selectedType = EventType.absence;
  DateTime _selectedDate = DateTime.now();
  final _valueController = TextEditingController();
  final _commentController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.event != null) {
      _selectedType = widget.event!.type;
      _selectedDate = widget.event!.date;
      _valueController.text = widget.event!.value.toString();
      _commentController.text = widget.event!.comment ?? '';
    }
  }

  @override
  void dispose() {
    _valueController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _saveEvent() async {
    if (_formKey.currentState!.validate()) {
      final event = Event(
        employeeId: widget.employee.id!,
        type: _selectedType,
        date: _selectedDate,
        value: double.parse(_valueController.text),
        comment: _commentController.text,
      );

      if (widget.event == null) {
        await DatabaseHelper.instance.addEvent(event.toMap());
      } else {
        final updatedEvent = event.toMap();
        updatedEvent['id'] = widget.event!.id; // Ensure ID is preserved
        await DatabaseHelper.instance.updateEvent(updatedEvent);
      }

      if (mounted) {
        Navigator.pop(context, true); // Return true to indicate refresh needed
      }
    }
  }

  String _getLabelForValue() {
    switch (_selectedType) {
      case EventType.absence:
      case EventType.conge:
      case EventType.pont:
      case EventType.jourSup:
        return 'Nombre de Jours';
      case EventType.heureSup:
        return 'Nombre d\'Heures';
      case EventType.retard:
        return 'Minutes de Retard';
      default:
        return 'Montant (DA)';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.event == null ? 'Ajouter un Événement' : 'Modifier Événement',
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                DropdownButtonFormField<EventType>(
                  value: _selectedType,
                  decoration: const InputDecoration(
                    labelText: 'Type d\'Événement',
                  ),
                  items: EventType.values.map((type) {
                    return DropdownMenuItem(
                      value: type,
                      child: Text(
                        type.toString().split('.').last.toUpperCase(),
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    setState(() {
                      _selectedType = val!;
                      _valueController.clear();
                    });
                  },
                ),
                const SizedBox(height: 16),
                ListTile(
                  title: Text(
                    'Date: ${DateFormat('dd/MM/yyyy').format(_selectedDate)}',
                  ),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _selectedDate,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) {
                      setState(() => _selectedDate = picked);
                    }
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _valueController,
                  decoration: InputDecoration(labelText: _getLabelForValue()),
                  keyboardType: TextInputType.number,
                  validator: (value) => value!.isEmpty ? 'Requis' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _commentController,
                  decoration: const InputDecoration(
                    labelText: 'Commentaire (Optionnel)',
                  ),
                  maxLines: 3,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _saveEvent,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: const Text('Enregistrer'),
                  ),
                ),
                if (widget.event != null &&
                    widget.event!.type == EventType.absence) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        // Convert to Leave
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('Convertir en Congé'),
                            content: const Text(
                              'Voulez-vous transformer cette absence en congé payé ?',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context, false),
                                child: const Text('Annuler'),
                              ),
                              ElevatedButton(
                                onPressed: () => Navigator.pop(context, true),
                                child: const Text('Convertir'),
                              ),
                            ],
                          ),
                        );

                        if (confirm == true) {
                          setState(() {
                            _selectedType = EventType.conge;
                            _commentController.text =
                                '${_commentController.text} (Ex-Absence convertie)';
                          });
                          // Auto-save
                          _saveEvent();
                        }
                      },
                      icon: const Icon(Icons.transform),
                      label: const Text('Convertir en Congé'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
