import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../auth_controller.dart';
import '../widgets/auth_form_fields.dart';
import '../widgets/auth_scaffold.dart';

const _educationLevels = {
  'matric': 'Matric / O-Levels',
  'intermediate': 'Intermediate / A-Levels',
  'undergraduate': 'Undergraduate',
  'graduate': 'Graduate',
  'postgraduate': 'Postgraduate',
  'other': 'Other',
};

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _fieldOfStudy = TextEditingController();
  String _educationLevel = 'undergraduate';
  bool _acceptTerms = false;
  bool _submitting = false;

  @override
  void dispose() {
    _fullName.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _fieldOfStudy.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_acceptTerms) {
      _showSnack('Please accept the Terms to continue.');
      return;
    }
    setState(() => _submitting = true);
    final ok = await ref.read(authControllerProvider.notifier).signup(
          fullName: _fullName.text.trim(),
          email: _email.text.trim(),
          password: _password.text,
          educationLevel: _educationLevel,
          fieldOfStudy: _fieldOfStudy.text.trim(),
          acceptTerms: _acceptTerms,
        );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (ok) {
      context.go('/');
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);

    return AuthScaffold(
      title: 'Create your account',
      subtitle: 'A few details to personalise your recommendations.',
      footer: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text(
            'Already have an account?',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13.5),
          ),
          const SizedBox(width: 6),
          TextButton(
            onPressed: _submitting ? null : () => openAuthScreen(context, ref, '/login'),
            child: const Text(
              'Sign in',
              style: TextStyle(
                color: AppColors.primaryBright,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      child: AutofillGroup(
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
              AuthTextField(
                controller: _fullName,
                label: 'Full name',
                prefixIcon: Icons.person_outline,
                autofillHints: const [AutofillHints.name],
                textInputAction: TextInputAction.next,
                validator: AuthValidators.fullName,
                enabled: !_submitting,
              ),
              const SizedBox(height: 14),
              AuthTextField(
                controller: _email,
                label: 'Email',
                hint: 'you@example.com',
                prefixIcon: Icons.mail_outline,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email, AutofillHints.username],
                textInputAction: TextInputAction.next,
                validator: AuthValidators.email,
                enabled: !_submitting,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                value: _educationLevel,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Education level',
                  prefixIcon: Icon(Icons.school_outlined, size: 20),
                ),
                items: _educationLevels.entries
                    .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)))
                    .toList(),
                onChanged: _submitting ? null : (v) => setState(() => _educationLevel = v ?? 'other'),
              ),
              const SizedBox(height: 14),
              AuthTextField(
                controller: _fieldOfStudy,
                label: 'Field of study (optional)',
                hint: 'e.g. Computer Science',
                prefixIcon: Icons.menu_book_outlined,
                textInputAction: TextInputAction.next,
                enabled: !_submitting,
              ),
              const SizedBox(height: 14),
              PasswordField(
                controller: _password,
                hint: 'Min 8 chars, letters + numbers',
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.next,
                validator: AuthValidators.password,
              ),
              const SizedBox(height: 14),
              PasswordField(
                controller: _confirm,
                label: 'Confirm password',
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                validator: (v) {
                  if ((v ?? '').isEmpty) return 'Please re-enter your password.';
                  if (v != _password.text) return 'Passwords do not match.';
                  return null;
                },
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    height: 24,
                    width: 24,
                    child: Checkbox(
                      value: _acceptTerms,
                      onChanged: _submitting
                          ? null
                          : (v) =>
                              setState(() => _acceptTerms = v ?? false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'I agree to the Terms of Service and Privacy Policy.',
                      style: TextStyle(
                        color: AppColors.textBody,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              GradientButton(
                label: 'Create account',
                onPressed: _submitting ? null : _submit,
                loading: _submitting,
                fullWidth: true,
                icon: Icons.arrow_forward_rounded,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
