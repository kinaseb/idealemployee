import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ideal_employee/models/calc/etiquette.dart';
import 'package:ideal_employee/models/calc/support.dart';
import 'package:ideal_employee/database/database_helper.dart';
import 'package:ideal_employee/services/supabase_service.dart';

class CalculPrixPage extends StatefulWidget {
  final TextEditingController txtLzBobM;
  final TextEditingController txtLzBobFille;
  final TextEditingController txtPrixSupport;
  final TextEditingController txtCoeficient;
  final TextEditingController txtPrixTTC;
  final TextEditingController txtPrixHT;
  final String choixInclureChute;
  final int nbrbobf;
  final int chutteBobMere;
  final double etiqbobMere;
  final double etiqbobFille;
  final double metrage; // Added
  final double prixrevienEtiquetteTTC;
  final NumberFormat formatnumeromillier;
  final ValueChanged<String?> onInclureChuteChanged;
  final VoidCallback onCoefChanged;
  final VoidCallback onPrixTTCChanged;
  final VoidCallback? onTransferToCoupe;
  final VoidCallback? onLoadArticle;
  final VoidCallback? onShare;

  const CalculPrixPage({
    super.key,
    required this.txtLzBobM,
    required this.txtLzBobFille,
    required this.txtPrixSupport,
    required this.txtCoeficient,
    required this.txtPrixTTC,
    required this.txtPrixHT,
    required this.choixInclureChute,
    required this.nbrbobf,
    required this.chutteBobMere,
    required this.etiqbobMere,
    required this.etiqbobFille,
    required this.metrage, // Added
    required this.prixrevienEtiquetteTTC,
    required this.formatnumeromillier,
    required this.onInclureChuteChanged,
    required this.onCoefChanged,
    required this.onPrixTTCChanged,
    this.onTransferToCoupe,
    this.onLoadArticle,
    this.onShare,
  });

  @override
  State<CalculPrixPage> createState() => _CalculPrixPageState();
}

class _CalculPrixPageState extends State<CalculPrixPage> {
  List<Support> _supports = [];
  Support? _selectedSupport;

  @override
  void initState() {
    super.initState();
    _loadSupports();
  }

  Future<void> _loadSupports() async {
    final data = await DatabaseHelper().getSupports();
    setState(() {
      _supports = data.map((e) => Support.fromMap(e)).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Action Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (widget.onLoadArticle != null)
                    ElevatedButton.icon(
                      onPressed: widget.onLoadArticle,
                      icon: const Icon(Icons.download),
                      label: const Text("Charger Article"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue.shade700,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  const SizedBox(width: 8),
                  if (widget.onShare != null)
                    ElevatedButton.icon(
                      onPressed: widget.onShare,
                      icon: const Icon(Icons.share),
                      label: const Text("Partager"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                        foregroundColor: Colors.white,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              // Support Selection and Price
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<Support>(
                      initialValue: _selectedSupport,
                      decoration: const InputDecoration(
                        labelText: 'Choisir Support',
                        prefixIcon: Icon(Icons.category),
                        border: OutlineInputBorder(),
                      ),
                      items: _supports.map((Support support) {
                        return DropdownMenuItem<Support>(
                          value: support,
                          child: Text(support.name),
                        );
                      }).toList(),
                      onChanged: (Support? newValue) {
                        setState(() {
                          _selectedSupport = newValue;
                          if (newValue != null) {
                            widget.txtPrixSupport.text =
                                newValue.currentPrice.toString();
                            // Trigger recalculation if needed, but the controller listener in parent should handle it
                            // However, setting text programmatically doesn't always trigger listeners?
                            // Actually it does NOT trigger 'addListener' callbacks usually?
                            // Wait, TextEditingController.text = ... DOES trigger notifyListeners.
                          }
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 1,
                    child: TextFormField(
                      controller: widget.txtPrixSupport,
                      decoration: const InputDecoration(
                        labelText: 'Prix Support (DA)',
                        prefixIcon: Icon(Icons.attach_money),
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: widget.txtLzBobFille,
                      decoration: const InputDecoration(
                        labelText: 'Laize Fille (mm)',
                        prefixIcon: Icon(Icons.arrow_right_alt),
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: widget.txtLzBobM,
                      decoration: const InputDecoration(
                        labelText: 'Laize Mère (mm)',
                        prefixIcon: Icon(Icons.line_weight),
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                      child: _buildInfoCard(
                          context,
                          'Bobines Filles',
                          '${widget.nbrbobf}',
                          Icons.copy,
                          Colors.blue.shade50)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _buildInfoCard(
                          context,
                          'Chute',
                          '${widget.chutteBobMere} mm',
                          Icons.cut,
                          Colors.orange.shade50,
                          textColor: Colors.red)),
                ],
              ),
              const SizedBox(height: 10),
              _buildInfoCard(
                  context,
                  'Étiquettes / Bobine Mère',
                  widget.formatnumeromillier.format(widget.etiqbobMere),
                  Icons.layers,
                  Colors.purple.shade50),
              const SizedBox(height: 10),
              _buildInfoCard(
                  context,
                  'Étiquettes / Bobine Fille',
                  widget.formatnumeromillier.format(widget.etiqbobFille),
                  Icons.layers_outlined,
                  Colors.purple.shade50),
              const Divider(height: 30, thickness: 1),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: widget.choixInclureChute,
                      decoration: const InputDecoration(
                        labelText: 'Inclure la chute',
                        prefixIcon: Icon(Icons.delete_outline),
                        border: OutlineInputBorder(),
                      ),
                      items:
                          Etiquette.includeWasteOptions.map((String inclure) {
                        return DropdownMenuItem<String>(
                            value: inclure, child: Text(inclure));
                      }).toList(),
                      onChanged: widget.onInclureChuteChanged,
                    ),
                  ),
                  if (widget.onTransferToCoupe != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: widget.onTransferToCoupe,
                      icon: const Icon(Icons.content_cut),
                      tooltip: "Transférer vers Coupe",
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.indigo,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              _buildInfoCard(
                context,
                'Prix de revient / étiquette',
                '${widget.formatnumeromillier.format(widget.prixrevienEtiquetteTTC)} DA',
                Icons.monetization_on_outlined,
                Colors.green.shade50,
                textColor: Colors.green.shade800,
              ),
              const Divider(height: 30, thickness: 1),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: widget.txtCoeficient,
                      decoration: const InputDecoration(
                        labelText: 'Coefficient',
                        prefixIcon: Icon(Icons.trending_up),
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (_) => widget.onCoefChanged(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: widget.txtPrixTTC,
                      decoration: const InputDecoration(
                        labelText: 'Prix Vente TTC',
                        prefixIcon: Icon(Icons.price_check),
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (_) => widget.onPrixTTCChanged(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildInfoCard(
                context,
                'Prix de vente HT',
                '${widget.txtPrixHT.text} DA',
                Icons.money_off,
                Colors.grey.shade200,
              ),
              const SizedBox(height: 20),
              if (_selectedSupport != null)
                ElevatedButton.icon(
                  onPressed: _deductStock,
                  icon: const Icon(Icons.inventory_2),
                  label: const Text('Déduire du Stock'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange.shade800,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _deductStock() async {
    if (_selectedSupport == null) return;

    final laize = int.tryParse(widget.txtLzBobM.text) ?? 0;
    if (laize == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Veuillez saisir la Laize Mère.')));
      return;
    }

    if (widget.metrage <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Métrage nécessaire invalide.')));
      return;
    }

    // Find stock
    try {
      final stockData =
          await SupabaseService().findStock(_selectedSupport!.id!, laize);

      if (stockData == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                  'Aucun stock trouvé pour ce support (${_selectedSupport!.name}) et cette laize ($laize mm).')));
        }
        return;
      }

      final stockId = stockData['id'];
      final stockLen = stockData['longueur'] as int;
      final currentQty = stockData['quantity'] as int;

      if (stockLen <= 0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Stock trouvé mais longueur invalide (0).')));
        }
        return;
      }

      // Calculate needed rolls
      final rollsNeeded = (widget.metrage / stockLen).ceil();

      if (mounted) {
        showDialog(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Confirmation Déduction Stock'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Support: ${_selectedSupport!.name}'),
                Text('Laize: $laize mm'),
                Text(
                    'Métrage nécessaire: ${widget.formatnumeromillier.format(widget.metrage)} m'),
                Text('Longueur bobine stock: $stockLen m'),
                const SizedBox(height: 10),
                Text('Bobines à déduire: $rollsNeeded',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('Stock actuel: $currentQty bobines'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Annuler'),
              ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(dialogContext);
                  try {
                    await SupabaseService().updateStockSupport(
                        stockId,
                        {'quantity': currentQty - rollsNeeded},
                        -rollsNeeded,
                        'Production (Calculateur)');

                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text('Stock mis à jour avec succès !'),
                          backgroundColor: Colors.green));
                    }
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text('Erreur: $e')));
                    }
                  }
                },
                child: const Text('Confirmer'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erreur recherche stock: $e')));
      }
    }
  }

  Widget _buildInfoCard(BuildContext context, String title, String value,
      IconData icon, Color color,
      {Color? textColor}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? Theme.of(context).cardColor : color;
    final txtColor = isDark ? Colors.white : (textColor ?? Colors.black87);

    return Card(
      elevation: 2,
      color: bgColor,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
        child: Column(
          children: [
            Icon(icon, color: txtColor, size: 24),
            const SizedBox(height: 4),
            Text(title,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: txtColor.withAlpha(179))),
            const SizedBox(height: 4),
            Text(value,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: txtColor)),
          ],
        ),
      ),
    );
  }
}
