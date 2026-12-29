import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../auth_controller.dart';
import '../widgets/auth_form_fields.dart';
import '../widgets/auth_scaffold.dart';

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key, this.initialToken});

  /// Pre-filled when the user arrives via a /reset-password?token=... link.
  final String? initialToken;

  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _token;
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _submitting = false;
  String? _successMessage;

  @override
  void initState() {
    super.initState();
    _token = TextEditingController(text: widget.initialToken ?? '');
  }

  @override
  void dispose() {
    _token.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _successMessage = null;
    });
    final msg = await ref.read(authControllerProvider.notifier).resetPassword(
          token: _token.text.trim(),
          newPassword: _password.text,
        );
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _successMessage = msg;
    });
    if (msg != null) {
      // After a successful reset, nudge the user to sign in.
      await Future<void>.delayed(const Duration(seconds: 1));
      if (mounted) context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);

    return AuthScaffold(
      title: 'Choose a new password',
      subtitle: 'Enter the reset code from your email and set a new password.',
      footer: TextButton(
        onPressed: _submitting ? null : () => openAuthScreen(context, ref, '/login'),
        child: const Text('Back to sign in'),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (auth.error != null)
              AuthErrorBanner(
                message: auth.error!,
                onClose: () => ref.read(authControllerProvider.notifier).clearError(),
              ),
            if (_successMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.successTint,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_outline, color: AppColors.success, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(_successMessage!, style: const TextStyle(color: AppColors.success)),
                    ),
                  ],
                ),
              ),
            AuthTextField(
              controller: _token,
              label: 'Reset code',
              prefixIcon: Icons.vpn_key_outlined,
              textInputAction: TextInputAction.next,
              validator: (v) =>
                  AuthValidators.required(v, field: 'Reset code'),
              enabled: !_submitting,
            ),
            const SizedBox(height: 14),
            PasswordField(
              controller: _password,
              label: 'New password',
              hint: 'Min 8 chars, letters + numbers',
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.next,
              validator: AuthValidators.password,
            ),
            const SizedBox(height: 14),
            PasswordField(
              controller: _confirm,
              label: 'Confirm new password',
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              validator: (v) {
                if ((v ?? '').isEmpty) return 'Please re-enter your password.';
                if (v != _password.text) return 'Passwords do not match.';
                return null;
              },
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Text('Update password'),
            ),
          ],
        ),
      ),
    );
  }
}
