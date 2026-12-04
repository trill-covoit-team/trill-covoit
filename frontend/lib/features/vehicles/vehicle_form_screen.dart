import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/theme/tokens.dart';
import 'package:trill_covoit/core/widgets/app_error_banner.dart';
import 'package:trill_covoit/features/vehicles/vehicle_provider.dart';

class VehicleFormScreen extends StatefulWidget {
  const VehicleFormScreen({super.key});

  @override
  State<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends State<VehicleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _brandController;
  late final TextEditingController _modelController;
  late final TextEditingController _capacityController;
  bool _hasSubmitted = false;

  @override
  void initState() {
    super.initState();
    _brandController = TextEditingController();
    _modelController = TextEditingController();
    _capacityController = TextEditingController();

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
  }

  Future<void> _submit() async {
    if (!_hasSubmitted) {
      setState(() => _hasSubmitted = true);
    }
    if (!_formKey.currentState!.validate()) return;

    final brand = _brandController.text.trim();
    final model = _modelController.text.trim();
    final capacity = int.parse(_capacityController.text.trim());

    final ok = await context.read<VehicleProvider>().createVehicle(
      brand: brand,
      model: model,
      passengerCapacity: capacity,
    );

    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Véhicule ajouté.')));
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<VehicleProvider>();
    final colors = Theme.of(context).colorScheme;
    final fieldErrors = provider.fieldErrors;

    return Scaffold(
      appBar: AppBar(title: const Text('Ajouter un véhicule')),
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
                if (!provider.isSubmitting) _submit();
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
              onPressed: provider.isSubmitting ? null : _submit,
              child: provider.isSubmitting
                  ? SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colors.onPrimary,
                      ),
                    )
                  : const Text('Ajouter'),
            ),
          ],
        ),
      ),
    );
  }
}
