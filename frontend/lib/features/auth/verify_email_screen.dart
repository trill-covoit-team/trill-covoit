import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/theme/tokens.dart';
import 'package:trill_covoit/core/widgets/app_error_banner.dart';
import 'package:trill_covoit/features/auth/auth_provider.dart';
import 'package:trill_covoit/features/auth/login_screen.dart';

class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({
    super.key,
    required this.email,
    this.initialMessage,
  });

  final String email;
  final String? initialMessage;

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _controllers = List.generate(6, (_) => TextEditingController());
  final _focusNodes = List.generate(6, (_) => FocusNode());

  bool _verified = false;
  bool _showInitialMessage = true;
  String? _localError;

  String get _code => _controllers.map((c) => c.text).join();

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < _focusNodes.length; i++) {
      _focusNodes[i].addListener(() {
        if (_focusNodes[i].hasFocus) {
          _controllers[i].selection = TextSelection(
            baseOffset: 0,
            extentOffset: _controllers[i].text.length,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _onDigitChanged(int index, String value) {
    final auth = context.read<AuthProvider>();
    if (_verified || auth.isLoading) return;

    auth.clearMessages();
    setState(() {
      _localError = null;
      _showInitialMessage = false;
    });

    if (value.length > 1) {
      // Un code collé remplit les cases d'un coup à partir de la case courante (ou 0 si >= 6 chiffres).
      final start = value.length >= 6 ? 0 : index;
      final digits = value.substring(0, math.min(value.length, 6 - start));
      for (var i = start; i < 6; i++) {
        _controllers[i].text = i - start < digits.length
            ? digits[i - start]
            : '';
      }
      final nextIndex = math.min(start + digits.length, 5);
      _focusNodes[nextIndex].requestFocus();
    } else if (value.isNotEmpty && index < 5) {
      _focusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }

    if (_controllers.every((c) => c.text.length == 1)) {
      _submit();
    }
  }

  void _resetDigits() {
    for (final controller in _controllers) {
      controller.clear();
    }
    _focusNodes.first.requestFocus();
  }

  Future<void> _submit() async {
    final auth = context.read<AuthProvider>();
    if (_verified || auth.isLoading) return;

    if (!RegExp(r'^\d{6}$').hasMatch(_code)) {
      setState(() {
        _localError = 'Veuillez saisir les 6 chiffres du code.';
        _showInitialMessage = false;
      });
      final firstEmpty = _controllers.indexWhere((c) => c.text.isEmpty);
      _focusNodes[firstEmpty < 0 ? 0 : firstEmpty].requestFocus();
      return;
    }

    setState(() {
      _localError = null;
      _showInitialMessage = false;
    });
    FocusScope.of(context).unfocus();

    final success = await auth.verifyEmail(email: widget.email, code: _code);
    if (!mounted) return;

    if (success) {
      auth.setPendingVerificationEmail(null);
      setState(() => _verified = true);
    } else {
      _resetDigits();
    }
  }

  Widget _buildDigitBox(int index, ThemeData theme, bool isLoading) {
    return SizedBox(
      width: kMinTouch,
      child: Semantics(
        label: 'Chiffre ${index + 1} sur 6',
        child: TextField(
          key: ValueKey('verify-digit-$index'),
          controller: _controllers[index],
          focusNode: _focusNodes[index],
          enabled: !isLoading && !_verified,
          keyboardType: TextInputType.number,
          textInputAction: index < 5
              ? TextInputAction.next
              : TextInputAction.done,
          autofillHints: index == 0 ? const [AutofillHints.oneTimeCode] : null,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
          decoration: const InputDecoration(
            hintText: '–',
            constraints: BoxConstraints(minHeight: kMinTouch),
            contentPadding: EdgeInsets.symmetric(
              horizontal: AppSpace.s4,
              vertical: AppSpace.s12,
            ),
          ),
          onChanged: (value) => _onDigitChanged(index, value),
          onSubmitted: (_) => _submit(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final errorMessage = _localError ?? auth.errorMessage;

    return PopScope(
      canPop: !auth.isLoading,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Validation email'),
          automaticallyImplyLeading: !auth.isLoading,
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.s16),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              Text(
                'Vérifiez votre email',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpace.s8),
              Text(
                'Saisissez le code à 6 chiffres envoyé à :',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpace.s4),
              Text(widget.email, style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpace.s24),
              if (_showInitialMessage &&
                  widget.initialMessage != null &&
                  !_verified) ...[
                _InfoBanner(message: widget.initialMessage!),
                const SizedBox(height: AppSpace.s16),
              ],
              if (_verified) ...[
                const Icon(
                  Icons.check_circle,
                  size: AppSpace.s48,
                  color: AppColors.success,
                ),
                const SizedBox(height: AppSpace.s16),
                _InfoBanner(
                  message:
                      auth.successMessage ??
                      'Votre adresse email a été validée.',
                ),
                const SizedBox(height: AppSpace.s24),
                FilledButton(
                  key: const ValueKey('verify-done-button'),
                  onPressed: () {
                    auth.clearMessages();
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute<void>(
                        builder: (_) => LoginScreen(
                          initialEmail: widget.email,
                          initialMessage: 'Votre adresse email a été validée.',
                        ),
                      ),
                    );
                  },
                  child: const Text('Se connecter'),
                ),
              ] else ...[
                if (errorMessage != null) ...[
                  AppErrorBanner(message: errorMessage),
                  const SizedBox(height: AppSpace.s16),
                ],
                AutofillGroup(
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: AppSpace.s8,
                    runSpacing: AppSpace.s12,
                    children: List.generate(
                      6,
                      (index) => _buildDigitBox(index, theme, auth.isLoading),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.s12),
                Text(
                  'Vous pouvez coller le code reçu par email.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpace.s24),
                FilledButton(
                  key: const ValueKey('verify-submit-button'),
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
                      : const Text('Valider mon email'),
                ),
              ],
            ],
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
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}
