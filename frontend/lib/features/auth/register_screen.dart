import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/theme/tokens.dart';
import 'package:trill_covoit/core/widgets/app_error_banner.dart';
import 'package:trill_covoit/features/auth/auth_provider.dart';
import 'package:trill_covoit/features/auth/legal_texts.dart';
import 'package:trill_covoit/features/auth/login_screen.dart';
import 'package:trill_covoit/features/auth/verify_email_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  late final TapGestureRecognizer _termsRecognizer;
  late final TapGestureRecognizer _privacyRecognizer;

  bool _obscurePassword = true;
  bool _termsAccepted = false;
  bool _showTermsError = false;
  bool _hasSubmitted = false;

  @override
  void initState() {
    super.initState();
    _termsRecognizer = TapGestureRecognizer()
      ..onTap = () => _showLegalDialog(privacy: false);
    _privacyRecognizer = TapGestureRecognizer()
      ..onTap = () => _showLegalDialog(privacy: true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AuthProvider>().clearMessages();
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _termsRecognizer.dispose();
    _privacyRecognizer.dispose();
    super.dispose();
  }

  void _clearBackendErrorsIfNeeded() {
    context.read<AuthProvider>().clearMessages();
  }

  String? _validateEmail(String? value) {
    final email = (value ?? '').trim();
    if (email.isEmpty) {
      return "L'adresse email est obligatoire.";
    }
    if (email.length > 255) {
      return "L'adresse email ne doit pas dépasser 255 caractères.";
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
    if (password.length < 8) {
      return 'Le mot de passe doit contenir au moins 8 caractères.';
    }
    // BCrypt tronque au-delà de 72 octets UTF-8 (aligné sur @MaxUtf8Bytes côté API).
    if (utf8.encode(password).length > 72) {
      return 'Le mot de passe est trop long.';
    }
    return null;
  }

  Future<void> _showLegalDialog({required bool privacy}) async {
    if (context.read<AuthProvider>().isLoading) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          privacy ? LegalTexts.privacyTitle : LegalTexts.termsTitle,
        ),
        content: SingleChildScrollView(
          child: Text(privacy ? LegalTexts.privacy : LegalTexts.terms),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    final auth = context.read<AuthProvider>();
    if (auth.isLoading) return;

    setState(() {
      _hasSubmitted = true;
      _showTermsError = !_termsAccepted;
    });

    final formValid = _formKey.currentState!.validate();
    if (!formValid || !_termsAccepted) return;

    FocusScope.of(context).unfocus();
    final email = _emailController.text.trim();
    final success = await auth.register(
      email: email,
      password: _passwordController.text,
      termsAccepted: _termsAccepted,
    );

    if (!mounted || !success) return;
    _passwordController.clear();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => VerifyEmailScreen(
          email: email,
          initialMessage: auth.successMessage,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final fieldErrors = auth.fieldErrors;
    final termsBackendError = fieldErrors?['termsAccepted'] as String?;

    return PopScope(
      canPop: !auth.isLoading,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Inscription'),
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
                Text(
                  'Créer un compte',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpace.s8),
                Text(
                  'Renseignez votre email et choisissez un mot de passe pour rejoindre TRILL Covoit’.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpace.s24),
                if (auth.errorMessage != null) ...[
                  AppErrorBanner(message: auth.errorMessage!),
                  const SizedBox(height: AppSpace.s16),
                ],
                TextFormField(
                  key: const ValueKey('register-email-field'),
                  controller: _emailController,
                  enabled: !auth.isLoading,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  onChanged: (_) => _clearBackendErrorsIfNeeded(),
                  decoration: InputDecoration(
                    labelText: 'Adresse email',
                    hintText: 'etudiant@univ-tlse3.fr',
                    errorText: fieldErrors?['email'] as String?,
                  ),
                  validator: _validateEmail,
                ),
                const SizedBox(height: AppSpace.s16),
                TextFormField(
                  key: const ValueKey('register-password-field'),
                  controller: _passwordController,
                  enabled: !auth.isLoading,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.newPassword],
                  onChanged: (_) {
                    _clearBackendErrorsIfNeeded();
                    setState(() {});
                  },
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'Mot de passe',
                    hintText: '8 caractères minimum',
                    errorText: fieldErrors?['password'] as String?,
                    suffixIcon: IconButton(
                      key: const ValueKey('register-password-visibility'),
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
                const SizedBox(height: AppSpace.s12),
                _PasswordStrength(password: _passwordController.text),
                const SizedBox(height: AppSpace.s16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Checkbox(
                      key: const ValueKey('register-terms-checkbox'),
                      value: _termsAccepted,
                      onChanged: auth.isLoading
                          ? null
                          : (checked) {
                              _clearBackendErrorsIfNeeded();
                              setState(() {
                                _termsAccepted = checked ?? false;
                                if (_termsAccepted) _showTermsError = false;
                              });
                            },
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: AppSpace.s12),
                        child: Text.rich(
                          TextSpan(
                            style: theme.textTheme.bodyMedium,
                            children: [
                              const TextSpan(text: "J'accepte les "),
                              TextSpan(
                                text: "conditions d'utilisation",
                                style: TextStyle(
                                  color: colors.primary,
                                  decoration: TextDecoration.underline,
                                ),
                                recognizer: auth.isLoading
                                    ? null
                                    : _termsRecognizer,
                              ),
                              const TextSpan(text: ' et la '),
                              TextSpan(
                                text: 'politique de confidentialité',
                                style: TextStyle(
                                  color: colors.primary,
                                  decoration: TextDecoration.underline,
                                ),
                                recognizer: auth.isLoading
                                    ? null
                                    : _privacyRecognizer,
                              ),
                              const TextSpan(text: '.'),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_showTermsError || termsBackendError != null) ...[
                  const SizedBox(height: AppSpace.s8),
                  Padding(
                    padding: const EdgeInsets.only(left: AppSpace.s12),
                    child: Text(
                      termsBackendError ??
                          "Vous devez accepter les conditions d'utilisation.",
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.error,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpace.s24),
                FilledButton(
                  key: const ValueKey('register-submit-button'),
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
                      : const Text('Créer mon compte'),
                ),
                const SizedBox(height: AppSpace.s12),
                TextButton(
                  key: const ValueKey('register-to-login-button'),
                  onPressed: auth.isLoading
                      ? null
                      : () {
                          auth.clearMessages();
                          Navigator.of(context).pushReplacement(
                            MaterialPageRoute<void>(
                              builder: (_) => const LoginScreen(),
                            ),
                          );
                        },
                  child: const Text('Déjà un compte ? Se connecter'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PasswordStrength extends StatelessWidget {
  const _PasswordStrength({required this.password});

  final String password;

  // Indication visuelle uniquement : la règle minimale reste 8 caractères.
  int get _score {
    if (password.isEmpty) return 0;
    if (password.length < 8) return 1;
    final variety = [
      RegExp('[a-z]'),
      RegExp('[A-Z]'),
      RegExp('[0-9]'),
      RegExp(r'[^a-zA-Z0-9]'),
    ].where((pattern) => pattern.hasMatch(password)).length;
    return variety >= 3 ? 3 : 2;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = [null, 'Faible', 'Moyenne', 'Forte'][_score];
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: LinearProgressIndicator(
            value: _score / 3,
            minHeight: AppSpace.s4,
            color: theme.colorScheme.primary,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
          ),
        ),
        if (label != null) ...[
          const SizedBox(height: AppSpace.s8),
          Text('Sécurité : $label', style: theme.textTheme.labelSmall),
        ],
      ],
    );

    if (label == null) {
      return ExcludeSemantics(child: content);
    }

    return Semantics(
      label: 'Sécurité du mot de passe : $label',
      excludeSemantics: true,
      child: content,
    );
  }
}
