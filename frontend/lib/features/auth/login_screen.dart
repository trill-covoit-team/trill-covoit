import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/theme/tokens.dart';
import 'package:trill_covoit/core/widgets/app_error_banner.dart';
import 'package:trill_covoit/features/auth/auth_provider.dart';
import 'package:trill_covoit/features/auth/register_screen.dart';
import 'package:trill_covoit/features/auth/verify_email_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.initialEmail = '',
    this.initialMessage,
  });

  final String initialEmail;
  final String? initialMessage;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _hasSubmitted = false;
  late String? _infoMessage;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
    _infoMessage = widget.initialMessage;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AuthProvider>().clearMessages();
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    context.read<AuthProvider>().clearMessages();
    if (_infoMessage != null) {
      setState(() => _infoMessage = null);
    }
  }

  String? _validateEmail(String? value) {
    final email = (value ?? '').trim();
    if (email.isEmpty) {
      return "L'adresse email est obligatoire.";
    }
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return "L'adresse email est invalide.";
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) {
      return 'Le mot de passe est obligatoire.';
    }
    // BCrypt tronque au-delà de 72 octets UTF-8 (aligné sur @MaxUtf8Bytes côté API).
    if (utf8.encode(password).length > 72) {
      return 'Le mot de passe est trop long.';
    }
    return null;
  }

  Future<void> _submit() async {
    final auth = context.read<AuthProvider>();
    if (auth.isLoading) return;

    setState(() {
      _hasSubmitted = true;
      _infoMessage = null;
    });

    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    final email = _emailController.text.trim();
    // Réinitialise tout email en attente issu d'une tentative précédente.
    auth.setPendingVerificationEmail(null);

    final success = await auth.login(
      email: email,
      password: _passwordController.text,
    );
    if (!mounted) return;

    if (success) {
      _passwordController.clear();
      return;
    }

    if (auth.pendingVerificationEmail == email) {
      _passwordController.clear();
      final message = auth.errorMessage;
      auth.clearMessages();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => VerifyEmailScreen(
            email: email,
            initialMessage: message,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final fieldErrors = auth.fieldErrors;

    return PopScope(
      canPop: !auth.isLoading,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Connexion'),
          automaticallyImplyLeading: !auth.isLoading,
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            autovalidateMode: _hasSubmitted
                ? AutovalidateMode.onUserInteraction
                : AutovalidateMode.disabled,
            child: ListView(
              padding: const EdgeInsets.all(AppSpace.s16),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                Text('Bon retour !', style: theme.textTheme.headlineSmall),
                const SizedBox(height: AppSpace.s8),
                Text(
                  'Connectez-vous pour retrouver votre profil et vos trajets.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpace.s24),
                if (_infoMessage != null) ...[
                  _InfoBanner(message: _infoMessage!),
                  const SizedBox(height: AppSpace.s16),
                ],
                if (auth.errorMessage != null) ...[
                  AppErrorBanner(message: auth.errorMessage!),
                  const SizedBox(height: AppSpace.s16),
                ],
                TextFormField(
                  key: const ValueKey('login-email-field'),
                  controller: _emailController,
                  enabled: !auth.isLoading,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  onChanged: (_) => _onFieldChanged(),
                  decoration: InputDecoration(
                    labelText: 'Adresse email',
                    hintText: 'etudiant@univ-tlse3.fr',
                    errorText: fieldErrors?['email'] as String?,
                  ),
                  validator: _validateEmail,
                ),
                const SizedBox(height: AppSpace.s16),
                TextFormField(
                  key: const ValueKey('login-password-field'),
                  controller: _passwordController,
                  enabled: !auth.isLoading,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  onChanged: (_) => _onFieldChanged(),
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'Mot de passe',
                    errorText: fieldErrors?['password'] as String?,
                    suffixIcon: IconButton(
                      key: const ValueKey('login-password-visibility'),
                      tooltip: _obscurePassword
                          ? 'Afficher le mot de passe'
                          : 'Masquer le mot de passe',
                      onPressed: auth.isLoading
                          ? null
                          : () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  validator: _validatePassword,
                ),
                const SizedBox(height: AppSpace.s24),
                FilledButton(
                  key: const ValueKey('login-submit-button'),
                  onPressed: auth.isLoading ? null : _submit,
                  child: auth.isLoading
                      ? SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.onPrimary,
                          ),
                        )
                      : const Text('Se connecter'),
                ),
                const SizedBox(height: AppSpace.s12),
                TextButton(
                  key: const ValueKey('login-to-register-button'),
                  onPressed: auth.isLoading
                      ? null
                      : () {
                          auth.clearMessages();
                          Navigator.of(context).pushReplacement(
                            MaterialPageRoute<void>(
                              builder: (_) => const RegisterScreen(),
                            ),
                          );
                        },
                  child: const Text('Pas encore de compte ? Créer un compte'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colors.primary.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline, color: colors.primary, size: 20),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(message, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
