import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/theme/tokens.dart';
import 'package:trill_covoit/core/widgets/app_error_banner.dart';
import 'package:trill_covoit/features/vehicles/vehicle.dart';
import 'package:trill_covoit/features/vehicles/vehicle_provider.dart';

class VehicleFormScreen extends StatefulWidget {
  final Vehicle? vehicle;

  const VehicleFormScreen({super.key, this.vehicle});

  @override
  State<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends State<VehicleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _brandController;
  late final TextEditingController _modelController;
  late final TextEditingController _capacityController;

  late final String _initialBrand;
  late final String _initialModel;
  bool _hasSubmitted = false;

  bool get _isEditing => widget.vehicle != null;

  @override
  void initState() {
    super.initState();
    _initialBrand = widget.vehicle?.brand.trim() ?? '';
    _initialModel = widget.vehicle?.model.trim() ?? '';
    final initialCapacity = widget.vehicle?.passengerCapacity.toString() ?? '';

    _brandController = TextEditingController(text: _initialBrand);
    _modelController = TextEditingController(text: _initialModel);
    _capacityController = TextEditingController(text: initialCapacity);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<VehicleProvider>().clearSubmitError();
    });
  }

  @override
  void dispose() {
    _brandController.dispose();
    _modelController.dispose();
    _capacityController.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    context.read<VehicleProvider>().clearSubmitError();
    if (_isEditing) {
      setState(() {});
    }
  }

  bool get _hasChanges {
    if (!_isEditing) return true;
    final currentCapacity = int.tryParse(_capacityController.text.trim());
    return _brandController.text.trim() != _initialBrand ||
        _modelController.text.trim() != _initialModel ||
        currentCapacity != widget.vehicle!.passengerCapacity;
  }

  Future<void> _submit() async {
    if (!_hasSubmitted) {
      setState(() => _hasSubmitted = true);
    }
    if (!_formKey.currentState!.validate() || !_hasChanges) return;

    final brand = _brandController.text.trim();
    final model = _modelController.text.trim();
    final capacity = int.parse(_capacityController.text.trim());

    final provider = context.read<VehicleProvider>();
    final bool ok;
    if (_isEditing) {
      final existing = widget.vehicle!;
      ok = await provider.updateVehicle(
        vehicleId: existing.vehicleId,
        brand: brand != _initialBrand ? brand : null,
        model: model != _initialModel ? model : null,
        passengerCapacity: capacity != existing.passengerCapacity
            ? capacity
            : null,
      );
    } else {
      ok = await provider.createVehicle(
        brand: brand,
        model: model,
        passengerCapacity: capacity,
      );
    }

    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing ? 'Véhicule mis à jour.' : 'Véhicule ajouté.',
          ),
        ),
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<VehicleProvider>();
    final colors = Theme.of(context).colorScheme;
    final fieldErrors = provider.fieldErrors;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditing ? 'Modifier le véhicule' : 'Ajouter un véhicule',
        ),
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: _hasSubmitted
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.s16),
          children: [
            if (provider.submitErrorMessage != null) ...[
              AppErrorBanner(message: provider.submitErrorMessage!),
              const SizedBox(height: AppSpace.s16),
            ],
            TextFormField(
              controller: _brandController,
              enabled: !provider.isSubmitting,
              onChanged: (_) => _onFieldChanged(),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              maxLength: 100,
              decoration: InputDecoration(
                labelText: 'Marque',
                hintText: 'Ex. Renault',
                errorText: fieldErrors?['brand'] as String?,
              ),
              validator: (value) {
                final trimmed = (value ?? '').trim();
                if (trimmed.isEmpty) {
                  return 'La marque du véhicule est obligatoire.';
                }
                if (trimmed.length > 100) {
                  return 'La marque du véhicule ne doit pas dépasser 100 caractères.';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpace.s12),
            TextFormField(
              controller: _modelController,
              enabled: !provider.isSubmitting,
              onChanged: (_) => _onFieldChanged(),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              maxLength: 100,
              decoration: InputDecoration(
                labelText: 'Modèle',
                hintText: 'Ex. Clio',
                errorText: fieldErrors?['model'] as String?,
              ),
              validator: (value) {
                final trimmed = (value ?? '').trim();
                if (trimmed.isEmpty) {
                  return 'Le modèle du véhicule est obligatoire.';
                }
                if (trimmed.length > 100) {
                  return 'Le modèle du véhicule ne doit pas dépasser 100 caractères.';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpace.s12),
            TextFormField(
              controller: _capacityController,
              enabled: !provider.isSubmitting,
              onChanged: (_) => _onFieldChanged(),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) {
                if (_hasChanges && !provider.isSubmitting) _submit();
              },
              decoration: InputDecoration(
                labelText: 'Nombre de places passagers',
                hintText: 'Ex. 4',
                errorText: fieldErrors?['passengerCapacity'] as String?,
              ),
              validator: (value) {
                final trimmed = (value ?? '').trim();
                if (trimmed.isEmpty) {
                  return 'Le nombre de places du véhicule est obligatoire.';
                }
                final parsed = int.tryParse(trimmed);
                if (parsed == null || parsed <= 0) {
                  return 'Le nombre de places du véhicule doit être un entier positif.';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpace.s24),
            FilledButton(
              onPressed: _hasChanges && !provider.isSubmitting ? _submit : null,
              child: provider.isSubmitting
                  ? SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colors.onPrimary,
                      ),
                    )
                  : Text(_isEditing ? 'Enregistrer' : 'Ajouter'),
            ),
          ],
        ),
      ),
    );
  }
}
