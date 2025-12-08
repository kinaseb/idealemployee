import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import '../models/employee.dart';
import '../providers/employee_provider.dart';

class EmployeeFormScreen extends StatefulWidget {
  final Employee? employee;

  const EmployeeFormScreen({super.key, this.employee});

  @override
  State<EmployeeFormScreen> createState() => _EmployeeFormScreenState();
}

class _EmployeeFormScreenState extends State<EmployeeFormScreen> {
  final _formKey = GlobalKey<FormState>();

  // Controllers
  late TextEditingController _firstNameController;
  late TextEditingController _lastNameController;
  late TextEditingController _salaryController;
  late TextEditingController _phone1Controller;
  late TextEditingController _phone2Controller;
  late TextEditingController _addressController;
  late TextEditingController _birthPlaceController;
  late TextEditingController _ninController;
  late TextEditingController _ssnController;
  late TextEditingController _bloodGroupController;
  late TextEditingController _educationLevelController;
  late TextEditingController _emergencyPhoneController;
  late TextEditingController _emergencyContactNameController;
  late TextEditingController _terminationReasonController;

  String? _photoPath;
  List<int> _weekendDays = [5, 6]; // Default Fri, Sat
  bool _isActive = true;
  DateTime _hireDate = DateTime.now();
  DateTime? _birthDate;

  @override
  void initState() {
    super.initState();
    _firstNameController = TextEditingController(
      text: widget.employee?.firstName ?? '',
    );
    _lastNameController = TextEditingController(
      text: widget.employee?.lastName ?? '',
    );
    _salaryController = TextEditingController(
      text: widget.employee?.baseSalary.toString() ?? '',
    );
    _phone1Controller = TextEditingController(
      text: widget.employee?.phone1 ?? '',
    );
    _phone2Controller = TextEditingController(
      text: widget.employee?.phone2 ?? '',
    );
    _addressController = TextEditingController(
      text: widget.employee?.address ?? '',
    );
    _birthPlaceController = TextEditingController(
      text: widget.employee?.birthPlace ?? '',
    );
    _ninController = TextEditingController(text: widget.employee?.nin ?? '');
    _ssnController = TextEditingController(text: widget.employee?.ssn ?? '');
    _bloodGroupController = TextEditingController(
      text: widget.employee?.bloodGroup ?? '',
    );
    _educationLevelController = TextEditingController(
      text: widget.employee?.educationLevel ?? '',
    );
    _emergencyPhoneController = TextEditingController(
      text: widget.employee?.emergencyPhone ?? '',
    );
    _emergencyContactNameController = TextEditingController(
      text: widget.employee?.emergencyContactName ?? '',
    );
    _terminationReasonController = TextEditingController(
      text: widget.employee?.terminationReason ?? '',
    );

    _photoPath = widget.employee?.photoPath;
    if (widget.employee != null) {
      _weekendDays = List.from(widget.employee!.weekendDays);
      _isActive = widget.employee!.isActive;
      _hireDate = widget.employee!.hireDate;
      _birthDate = widget.employee!.birthDate;
    }
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _salaryController.dispose();
    _phone1Controller.dispose();
    _phone2Controller.dispose();
    _addressController.dispose();
    _birthPlaceController.dispose();
    _ninController.dispose();
    _ssnController.dispose();
    _bloodGroupController.dispose();
    _educationLevelController.dispose();
    _emergencyPhoneController.dispose();
    _emergencyContactNameController.dispose();
    _terminationReasonController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile != null) {
      setState(() {
        _photoPath = pickedFile.path;
      });
    }
  }

  Future<void> _selectDate(BuildContext context, bool isHireDate) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: isHireDate ? _hireDate : (_birthDate ?? DateTime(2000)),
      firstDate: DateTime(1950),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        if (isHireDate) {
          _hireDate = picked;
        } else {
          _birthDate = picked;
        }
      });
    }
  }

  void _saveEmployee() {
    if (_formKey.currentState!.validate()) {
      final employee = Employee(
        id: widget.employee?.id,
        firstName: _firstNameController.text,
        lastName: _lastNameController.text,
        photoPath: _photoPath,
        baseSalary: double.parse(_salaryController.text),
        hireDate: _hireDate,
        weekendDays: _weekendDays,
        isActive: _isActive,
        phone1: _phone1Controller.text,
        phone2: _phone2Controller.text,
        address: _addressController.text,
        birthDate: _birthDate,
        birthPlace: _birthPlaceController.text,
        nin: _ninController.text,
        ssn: _ssnController.text,
        bloodGroup: _bloodGroupController.text,
        educationLevel: _educationLevelController.text,
        emergencyPhone: _emergencyPhoneController.text,
        emergencyContactName: _emergencyContactNameController.text,
        terminationReason: !_isActive
            ? _terminationReasonController.text
            : null,
      );

      final provider = Provider.of<EmployeeProvider>(context, listen: false);
      if (widget.employee == null) {
        provider.addEmployee(employee);
      } else {
        provider.updateEmployee(employee);
      }

      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.employee == null ? 'Nouvel Employé' : 'Modifier Employé',
        ),
        actions: [
          IconButton(icon: const Icon(Icons.save), onPressed: _saveEmployee),
        ],
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              Center(
                child: GestureDetector(
                  onTap: _pickImage,
                  child: CircleAvatar(
                    radius: 50,
                    backgroundImage: _photoPath != null
                        ? FileImage(File(_photoPath!))
                        : null,
                    child: _photoPath == null
                        ? const Icon(Icons.camera_alt, size: 40)
                        : null,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              _buildSectionTitle('Informations Personnelles'),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _firstNameController,
                      decoration: const InputDecoration(labelText: 'Prénom'),
                      validator: (value) => value!.isEmpty ? 'Requis' : null,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _lastNameController,
                      decoration: const InputDecoration(labelText: 'Nom'),
                      validator: (value) => value!.isEmpty ? 'Requis' : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => _selectDate(context, false),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Date de Naissance',
                        ),
                        child: Text(
                          _birthDate == null
                              ? 'Sélectionner'
                              : '${_birthDate!.day}/${_birthDate!.month}/${_birthDate!.year}',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _birthPlaceController,
                      decoration: const InputDecoration(
                        labelText: 'Lieu de Naissance',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _addressController,
                decoration: const InputDecoration(labelText: 'Adresse'),
                maxLines: 2,
              ),
              const SizedBox(height: 24),
              _buildSectionTitle('Coordonnées & Urgence'),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _phone1Controller,
                      decoration: const InputDecoration(labelText: 'Tél 1'),
                      keyboardType: TextInputType.phone,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _phone2Controller,
                      decoration: const InputDecoration(labelText: 'Tél 2'),
                      keyboardType: TextInputType.phone,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _emergencyContactNameController,
                      decoration: const InputDecoration(
                        labelText: 'Nom Urgence',
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _emergencyPhoneController,
                      decoration: const InputDecoration(
                        labelText: 'Tél Urgence',
                      ),
                      keyboardType: TextInputType.phone,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _buildSectionTitle('Informations Professionnelles'),
              TextFormField(
                controller: _salaryController,
                decoration: const InputDecoration(
                  labelText: 'Salaire de Base (DA)',
                ),
                keyboardType: TextInputType.number,
                validator: (value) => value!.isEmpty ? 'Requis' : null,
              ),
              const SizedBox(height: 16),
              InkWell(
                onTap: () => _selectDate(context, true),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Date d\'Embauche',
                  ),
                  child: Text(
                    '${_hireDate.day}/${_hireDate.month}/${_hireDate.year}',
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _ninController,
                      decoration: const InputDecoration(labelText: 'NIN'),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _ssnController,
                      decoration: const InputDecoration(labelText: 'NSS'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _bloodGroupController.text.isNotEmpty
                          ? _bloodGroupController.text
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Groupe Sanguin',
                      ),
                      items: ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-']
                          .map((bg) {
                            return DropdownMenuItem(value: bg, child: Text(bg));
                          })
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          _bloodGroupController.text = val;
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _educationLevelController,
                      decoration: const InputDecoration(
                        labelText: 'Niveau d\'Étude',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildWeekendSelector(),
              const SizedBox(height: 16),
              SwitchListTile(
                title: const Text('Statut Actif'),
                value: _isActive,
                onChanged: (val) => setState(() => _isActive = val),
              ),
              if (!_isActive) ...[
                const SizedBox(height: 16),
                TextFormField(
                  controller: _terminationReasonController,
                  decoration: const InputDecoration(
                    labelText: 'Motif de départ / Arrêt',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 3,
                ),
              ],

              const SizedBox(height: 32),
              SafeArea(
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _saveEmployee,
                    icon: const Icon(Icons.save),
                    label: const Text('Enregistrer'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Colors.blueAccent,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ));
  }

  Widget _buildSectionTitle(String title) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.blueAccent,
          ),
        ),
        const Divider(),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildWeekendSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Jours de Weekend',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        Wrap(
          spacing: 8.0,
          children: List.generate(7, (index) {
            final dayIndex = index + 1;
            final dayName = _getDayName(dayIndex);
            final isSelected = _weekendDays.contains(dayIndex);
            return FilterChip(
              label: Text(dayName),
              selected: isSelected,
              onSelected: (selected) {
                setState(() {
                  if (selected) {
                    _weekendDays.add(dayIndex);
                  } else {
                    _weekendDays.remove(dayIndex);
                  }
                });
              },
            );
          }),
        ),
      ],
    );
  }

  String _getDayName(int index) {
    switch (index) {
      case 1:
        return 'Lun';
      case 2:
        return 'Mar';
      case 3:
        return 'Mer';
      case 4:
        return 'Jeu';
      case 5:
        return 'Ven';
      case 6:
        return 'Sam';
      case 7:
        return 'Dim';
      default:
        return '';
    }
  }
}
