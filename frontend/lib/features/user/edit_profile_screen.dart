import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/theme/tokens.dart';
import 'package:trill_covoit/core/widgets/app_error_banner.dart';
import 'package:trill_covoit/features/user/user_profile.dart';
import 'package:trill_covoit/features/user/user_provider.dart';

class EditProfileScreen extends StatefulWidget {
  final UserProfile profile;

  const EditProfileScreen({super.key, required this.profile});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _firstNameController;
  late final TextEditingController _lastNameController;
  late final TextEditingController _bioController;

  late final String _initialFirstName;
  late final String _initialLastName;
  late final String _initialBio;

  @override
  void initState() {
    super.initState();
    _initialFirstName = (widget.profile.firstName ?? '').trim();
    _initialLastName = (widget.profile.lastName ?? '').trim();
    _initialBio = (widget.profile.bio ?? '').trim();

    _firstNameController = TextEditingController(text: _initialFirstName)
      ..addListener(_onFieldChanged);
    _lastNameController = TextEditingController(text: _initialLastName)
      ..addListener(_onFieldChanged);
    _bioController = TextEditingController(text: _initialBio)
      ..addListener(_onFieldChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<UserProvider>().clearUpdateError();
    });
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    context.read<UserProvider>().clearUpdateError();
    setState(() {});
  }

  bool get _hasChanges =>
      _firstNameController.text.trim() != _initialFirstName ||
      _lastNameController.text.trim() != _initialLastName ||
      _bioController.text.trim() != _initialBio;

  bool get _isValid =>
      _validateFirstName(_firstNameController.text) == null &&
      _validateLastName(_lastNameController.text) == null &&
      _validateBio(_bioController.text) == null;

  String? _validateFirstName(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return _initialFirstName.isNotEmpty ? '2 caractères minimum.' : null;
    }
    if (trimmed.length < 2) {
      return '2 caractères minimum.';
    }
    if (trimmed.length > 100) {
      return '100 caractères maximum.';
    }
    return null;
  }

  String? _validateLastName(String? value) {
    if ((value ?? '').trim().length > 100) {
      return '100 caractères maximum.';
    }
    return null;
  }

  String? _validateBio(String? value) {
    if ((value ?? '').trim().length > 500) {
      return '500 caractères maximum.';
    }
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || !_hasChanges) return;

    final newFirstName = _firstNameController.text.trim();
    final newLastName = _lastNameController.text.trim();
    final newBio = _bioController.text.trim();

    final ok = await context.read<UserProvider>().updateProfile(
      firstName: newFirstName != _initialFirstName ? newFirstName : null,
      lastName: newLastName != _initialLastName ? newLastName : null,
      bio: newBio != _initialBio ? newBio : null,
    );

    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profil mis à jour.')));
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<UserProvider>();
    final colors = Theme.of(context).colorScheme;
    final fieldErrors = provider.fieldErrors;

    return Scaffold(
      appBar: AppBar(title: const Text('Modifier mon profil')),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.s16),
          children: [
            if (provider.updateErrorMessage != null) ...[
              AppErrorBanner(message: provider.updateErrorMessage!),
              const SizedBox(height: AppSpace.s16),
            ],
            TextFormField(
              controller: _firstNameController,
              enabled: !provider.isUpdating,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              maxLength: 100,
              decoration: InputDecoration(
                labelText: 'Prénom',
                errorText: fieldErrors?['firstName'] as String?,
              ),
              validator: _validateFirstName,
            ),
            const SizedBox(height: AppSpace.s12),
            TextFormField(
              controller: _lastNameController,
              enabled: !provider.isUpdating,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              maxLength: 100,
              decoration: InputDecoration(
                labelText: 'Nom',
                hintText: 'Optionnel',
                errorText: fieldErrors?['lastName'] as String?,
              ),
              validator: _validateLastName,
            ),
            const SizedBox(height: AppSpace.s12),
            TextFormField(
              controller: _bioController,
              enabled: !provider.isUpdating,
              maxLines: 4,
              maxLength: 500,
              decoration: InputDecoration(
                labelText: 'À propos',
                hintText: 'Parlez un peu de vos trajets...',
                alignLabelWithHint: true,
                errorText: fieldErrors?['bio'] as String?,
              ),
              validator: _validateBio,
            ),
            const SizedBox(height: AppSpace.s24),
            FilledButton(
              onPressed: _hasChanges && _isValid && !provider.isUpdating
                  ? _submit
                  : null,
              child: provider.isUpdating
                  ? SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colors.onPrimary,
                      ),
                    )
                  : const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }
}
