import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ideal_employee/models/calc/article.dart';
import 'package:ideal_employee/models/calc/client.dart';
import 'package:ideal_employee/models/calc/support.dart';
import 'package:ideal_employee/models/calc/machine.dart';
import 'package:ideal_employee/database/database_helper.dart';
import 'package:ideal_employee/services/supabase_service.dart';
import 'package:ideal_employee/widgets/avatar_image.dart';
import 'package:ideal_employee/widgets/image_zoom_dialog.dart';

class ArticleFormPage extends StatefulWidget {
  final Client client;
  final Article? article;

  const ArticleFormPage({super.key, required this.client, this.article});

  @override
  State<ArticleFormPage> createState() => _ArticleFormPageState();
}

class _ArticleFormPageState extends State<ArticleFormPage> {
  final _formKey = GlobalKey<FormState>();

  // Controllers
  late TextEditingController _nameController;
  late TextEditingController _typeAutreController;
  late TextEditingController _costPriceController;

  late TextEditingController _poseCountController;
  late TextEditingController _widthController;
  late TextEditingController _colorCountController;
  late TextEditingController _sleeveCaseController;
  late TextEditingController _labelsPerReelController;
  late TextEditingController _coreController;

  // State variables
  String? _photoPath;
  String _selectedType = 'etiquette';
  int? _selectedMachineId;
  int? _selectedSupportId;
  bool _isAmalgam = false;
  List<Support> _supports = [];
  bool _isLoadingSupports = true;
  List<Machine> _machines = [];
  bool _isLoadingMachines = true;

  // Machine Repeats
  List<double> _availableRepeats = [];
  double? _selectedRepeat;

  @override
  void initState() {
    super.initState();
    _initializeControllers();
    _loadSupports();
    _loadMachines();
    if (widget.article?.machineId != null) {
      _loadRepeatsForMachineId(widget.article!.machineId!);
    }
  }

  void _initializeControllers() {
    final a = widget.article;
    _nameController = TextEditingController(text: a?.name ?? '');
    _typeAutreController = TextEditingController(text: a?.typeAutre ?? '');
    _costPriceController = TextEditingController(
      text: a?.costPrice.toString() ?? '',
    );
    // _repeatController removed in favor of dropdown logic
    _poseCountController = TextEditingController(
      text: a?.poseCount.toString() ?? '',
    );
    _widthController = TextEditingController(text: a?.width.toString() ?? '');
    _colorCountController = TextEditingController(
      text: a?.colorCount.toString() ?? '',
    );
    _sleeveCaseController = TextEditingController(
      text: a?.sleeveCase.toString() ?? '',
    );
    _labelsPerReelController = TextEditingController(
      text: a?.labelsPerReel.toString() ?? '',
    );
    _coreController = TextEditingController(text: a?.core ?? '');

    if (a != null) {
      _photoPath = a.photo;
      _selectedType = a.type;
      _selectedMachineId = a.machineId;
      _selectedSupportId = a.supportId;
      _isAmalgam = a.amalgam;
      _selectedRepeat = a.repeat;
    }
  }

  Future<void> _loadMachines() async {
    final data = await DatabaseHelper().getMachines();
    setState(() {
      _machines = data.map((e) => Machine.fromMap(e)).toList();
      _isLoadingMachines = false;

      // If editing and machine not found (deleted?), clear selection
      if (_selectedMachineId != null &&
          !_machines.any((m) => m.id == _selectedMachineId)) {
        _selectedMachineId = null;
      }
    });
  }

  Future<void> _loadRepeatsForMachineId(int machineId) async {
    final machine = _machines.firstWhere(
      (m) => m.id == machineId,
      orElse: () => _machines.first,
    );
    final repeats = await DatabaseHelper().getRepeatsForMachine(
      machine.reference,
    );
    setState(() {
      _availableRepeats = repeats;
      if (_selectedRepeat != null &&
          !_availableRepeats.contains(_selectedRepeat)) {
        _availableRepeats.add(_selectedRepeat!);
        _availableRepeats.sort();
      }
    });
  }

  Future<void> _addRepeat(double value) async {
    if (_selectedMachineId == null) return;
    final machine = _machines.firstWhere((m) => m.id == _selectedMachineId);
    await DatabaseHelper().insertMachineRepeat(machine.reference, value);
    await _loadRepeatsForMachineId(_selectedMachineId!);
    setState(() {
      _selectedRepeat = value;
    });
  }

  Future<void> _loadSupports() async {
    final data = await DatabaseHelper().getSupports();
    setState(() {
      _supports = data.map((e) => Support.fromMap(e)).toList();
      _isLoadingSupports = false;

      // If editing and support not found (deleted?), clear selection
      if (_selectedSupportId != null &&
          !_supports.any((s) => s.id == _selectedSupportId)) {
        _selectedSupportId = null;
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _typeAutreController.dispose();
    _costPriceController.dispose();
    // _repeatController.dispose();
    _poseCountController.dispose();
    _widthController.dispose();
    _colorCountController.dispose();
    _sleeveCaseController.dispose();
    _labelsPerReelController.dispose();
    _coreController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: source);

    if (image != null) {
      setState(() {
        _photoPath = image.path;
      });
    }
  }

  Future<void> _saveArticle() async {
    if (_formKey.currentState!.validate()) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      try {
        String? photoUrl = _photoPath;

        // Upload image if it's a local file
        if (_photoPath != null && !_photoPath!.startsWith('http')) {
          final file = File(_photoPath!);
          final uploadedUrl = await SupabaseService().uploadImage(
            file,
            'articles',
          );
          if (uploadedUrl != null) {
            photoUrl = uploadedUrl;
          }
        }

        final article = Article(
          id: widget.article?.id,
          clientId: widget.client.id!,
          name: _nameController.text,
          photo: photoUrl,
          type: _selectedType,
          typeAutre: _selectedType == 'autre'
              ? _typeAutreController.text
              : null,
          supportId: _selectedSupportId,
          costPrice: double.tryParse(_costPriceController.text) ?? 0.0,
          repeat: _selectedRepeat ?? 0.0,
          poseCount: int.tryParse(_poseCountController.text) ?? 1,
          amalgam: _isAmalgam,
          width: double.tryParse(_widthController.text) ?? 0.0,
          machineId: _selectedMachineId,
          colorCount: int.tryParse(_colorCountController.text) ?? 0,
          sleeveCase: _selectedType == 'sleeve'
              ? (double.tryParse(_sleeveCaseController.text) ?? 0.0)
              : 0.0,
          labelsPerReel: int.tryParse(_labelsPerReelController.text) ?? 0,
          core: _coreController.text,
        );

        final articleData = article.toSupabaseMap();

        if (widget.article == null) {
          articleData.remove('id');
          // Save to Local DB
          try {
            final localId = await DatabaseHelper().insertArticle(
              article.toMap(),
            );
            print('✅ Article saved locally with ID: $localId');
          } catch (e) {
            print('❌ Local save failed: $e');
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Erreur sauvegarde locale: $e'),
                  backgroundColor: Colors.red,
                ),
              );
            }
            return;
          }

          // Save to Supabase (Async/Background if needed, or await)
          try {
            await SupabaseService().insertArticle(articleData);
          } catch (e) {
            print('Supabase sync failed: $e');
            // Queue for sync later?
          }
        } else {
          // Update Local DB
          await DatabaseHelper().updateArticle(article.toMap());

          // Update Supabase
          try {
            await SupabaseService().updateArticle(article.id!, articleData);
          } catch (e) {
            print('Supabase sync failed: $e');
          }
        }

        if (mounted) {
          Navigator.pop(context); // Close loading
          Navigator.pop(context); // Close form
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Article saved successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.article == null ? 'New Article' : 'Edit Article'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Image Picker
            Center(
              child: GestureDetector(
                onTap: () {
                  if (_photoPath != null) {
                    showDialog(
                      context: context,
                      builder: (context) => ImageZoomDialog(
                        imagePath: !_photoPath!.startsWith('http')
                            ? _photoPath
                            : null,
                        imageUrl: _photoPath!.startsWith('http')
                            ? _photoPath
                            : null,
                      ),
                    );
                  } else {
                    showModalBottomSheet(
                      context: context,
                      builder: (context) => SafeArea(
                        child: Wrap(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.photo_library),
                              title: const Text('Gallery'),
                              onTap: () {
                                Navigator.pop(context);
                                _pickImage(ImageSource.gallery);
                              },
                            ),
                            ListTile(
                              leading: const Icon(Icons.camera_alt),
                              title: const Text('Camera'),
                              onTap: () {
                                Navigator.pop(context);
                                _pickImage(ImageSource.camera);
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                },
                onLongPress: () {
                  // Allow changing image on long press if already set
                  showModalBottomSheet(
                    context: context,
                    builder: (context) => SafeArea(
                      child: Wrap(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.photo_library),
                            title: const Text('Gallery'),
                            onTap: () {
                              Navigator.pop(context);
                              _pickImage(ImageSource.gallery);
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.camera_alt),
                            title: const Text('Camera'),
                            onTap: () {
                              Navigator.pop(context);
                              _pickImage(ImageSource.camera);
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                },
                child: AvatarImage(
                  imagePath: _photoPath,
                  fallbackText: '',
                  radius: 60,
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Basic Info
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Nom de l\'article'),
              validator: (v) => v?.isEmpty == true ? 'Required' : null,
            ),
            const SizedBox(height: 12),

            // Type
            DropdownButtonFormField<String>(
              initialValue: _selectedType,
              decoration: const InputDecoration(labelText: 'Type'),
              items: ['etiquette', 'sleeve', 'autre']
                  .map(
                    (t) => DropdownMenuItem(
                      value: t,
                      child: Text(t.toUpperCase()),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _selectedType = v!),
            ),
            if (_selectedType == 'autre') ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _typeAutreController,
                decoration: const InputDecoration(labelText: 'Specify Type'),
                validator: (v) => _selectedType == 'autre' && v?.isEmpty == true
                    ? 'Required'
                    : null,
              ),
            ],
            const SizedBox(height: 12),

            // Support
            _isLoadingSupports
                ? const LinearProgressIndicator()
                : DropdownButtonFormField<int>(
                    initialValue: _selectedSupportId,
                    decoration: const InputDecoration(
                      labelText: 'Support (Material)',
                    ),
                    items: _supports
                        .map(
                          (s) => DropdownMenuItem(
                            value: s.id,
                            child: Text(
                              '${s.name} (${s.supplier ?? "No Supplier"})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _selectedSupportId = v),
                    validator: (v) => v == null ? 'Required' : null,
                    isExpanded: true,
                  ),
            const SizedBox(height: 12),

            // Machine and Repeat Selection
            _isLoadingMachines
                ? const LinearProgressIndicator()
                : DropdownButtonFormField<int>(
                    initialValue: _selectedMachineId,
                    decoration: const InputDecoration(labelText: 'Machine'),
                    items: _machines
                        .map(
                          (m) => DropdownMenuItem(
                            value: m.id,
                            child: Text(
                              m.displayName,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      setState(() {
                        _selectedMachineId = v;
                        _selectedRepeat =
                            null; // Reset repeat on machine change
                        if (v != null) {
                          _loadRepeatsForMachineId(v);
                        }
                      });
                    },
                    validator: (v) => v == null ? 'Required' : null,
                    isExpanded: true,
                  ),
            const SizedBox(height: 12),
            // Repeat Selection
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<double>(
                    initialValue: _selectedRepeat,
                    decoration: const InputDecoration(labelText: 'Repeat'),
                    items: _availableRepeats.map((r) {
                      return DropdownMenuItem(
                        value: r,
                        child: Text(
                          r.toString(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: (v) => setState(() => _selectedRepeat = v),
                    validator: (v) => v == null ? 'Required' : null,
                    isExpanded: true,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: _selectedMachineId == null
                      ? null
                      : () {
                          final controller = TextEditingController();
                          final machine = _machines.firstWhere(
                            (m) => m.id == _selectedMachineId,
                          );
                          showDialog(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: Text(
                                'Add Repeat for ${machine.reference}',
                              ),
                              content: TextField(
                                controller: controller,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Repeat Value',
                                ),
                                autofocus: true,
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text('Cancel'),
                                ),
                                TextButton(
                                  onPressed: () {
                                    final val = double.tryParse(
                                      controller.text,
                                    );
                                    if (val != null) {
                                      _addRepeat(val);
                                      Navigator.pop(context);
                                    }
                                  },
                                  child: const Text('Add'),
                                ),
                              ],
                            ),
                          );
                        },
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Technical Specs Row 1 (Modified)
            TextFormField(
              controller: _costPriceController,
              decoration: const InputDecoration(labelText: 'Prix revien'),
              keyboardType: TextInputType.number,
              validator: (v) => v?.isEmpty == true ? 'Required' : null,
            ),
            const SizedBox(height: 12),

            // Technical Specs Row 2
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _widthController,
                    decoration: const InputDecoration(
                      labelText: 'Largeur (Laize)',
                    ),
                    keyboardType: TextInputType.number,
                    validator: (v) => v?.isEmpty == true ? 'Required' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _poseCountController,
                    decoration: const InputDecoration(
                      labelText: 'Nombre de pose',
                    ),
                    keyboardType: TextInputType.number,
                    validator: (v) => v?.isEmpty == true ? 'Required' : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Colors (Moved out of Machine Row)
            TextFormField(
              controller: _colorCountController,
              decoration: const InputDecoration(
                labelText: 'Nombre de couleurs',
              ),
              keyboardType: TextInputType.number,
              validator: (v) => v?.isEmpty == true ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            const SizedBox(height: 12),

            // Sleeve Specific
            if (_selectedType == 'sleeve') ...[
              TextFormField(
                controller: _sleeveCaseController,
                decoration: const InputDecoration(labelText: 'Etuit (Case)'),
                keyboardType: TextInputType.number,
                validator: (v) => v?.isEmpty == true ? 'Required' : null,
              ),
              const SizedBox(height: 12),
            ],

            // Delivery Specs
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _labelsPerReelController,
                    decoration: const InputDecoration(
                      labelText: 'Livraison Etiq / bobine',
                    ),
                    keyboardType: TextInputType.number,
                    validator: (v) => v?.isEmpty == true ? 'Required' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _coreController,
                    decoration: const InputDecoration(
                      labelText: 'Livraison (Mandrin)',
                    ),
                    validator: (v) => v?.isEmpty == true ? 'Required' : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Amalgam
            SwitchListTile(
              title: const Text('Amalgam'),
              value: _isAmalgam,
              onChanged: (v) => setState(() => _isAmalgam = v),
            ),
            const SizedBox(height: 24),

            ElevatedButton(
              onPressed: _saveArticle,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: const Text('Ajouter Article'),
            ),
          ],
        ),
      ),
    );
  }
}
