import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../auth/auth_controller.dart';
import '../numerology_models.dart';
import '../numerology_providers.dart';

/// Form to enter name + birth date for numerology calculation.
class NameDetailsScreen extends ConsumerStatefulWidget {
  const NameDetailsScreen({super.key});
  @override
  ConsumerState<NameDetailsScreen> createState() =>
      _NameDetailsScreenState();
}

class _NameDetailsScreenState extends ConsumerState<NameDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _dateCtrl = TextEditingController();
  DateTime? _date;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    ref.listenManual<AsyncValue<NumerologyProfile?>>(numerologyProfileProvider, (_, next) {
      if (!next.isLoading) _prefill(next.valueOrNull);
    }, fireImmediately: true);
  }

  /// Starts with the saved details, or with the name of the account. Never
  /// replaces what the student has already entered.
  void _prefill(NumerologyProfile? saved) {
    if (_nameCtrl.text.isEmpty) {
      _nameCtrl.text = saved?.fullName ?? ref.read(authControllerProvider).session?.user.fullName ?? '';
    }
    final date = DateTime.tryParse(saved?.birthDate ?? '');
    if (_date == null && date != null) _setDate(date);
  }

  void _setDate(DateTime date) {
    _date = date;
    _dateCtrl.text =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _dateCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime(now.year - 20, 1, 1),
      firstDate: DateTime(1900),
      initialDatePickerMode: DatePickerMode.year, // a birth year is far from today
      lastDate: now,
      builder: (c, child) => Theme(
        data: Theme.of(c).copyWith(
          colorScheme: Theme.of(c).colorScheme.copyWith(
                primary: AppColors.primaryBright,
              ),
        ),
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (picked != null && mounted) _setDate(picked);
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_date == null) {
      setState(() => _error = 'Pick your birth date.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(numerologyActionsProvider)
          .save(fullName: _nameCtrl.text.trim(), birthDate: _dateCtrl.text);
      if (mounted) context.go('/numerology');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back,
                        color: AppColors.textBody),
                    onPressed: () => context.go('/numerology'),
                  ),
                  const SizedBox(width: 6),
                  const Flexible(
                    child: Text(
                      'Calculate Your Numbers',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.text,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                ],
              )
                  .animate()
                  .fadeIn(duration: 500.ms)
                  .slideY(begin: -0.1),
              const SizedBox(height: 18),
              GlassCard(
                padding: const EdgeInsets.all(26),
                hoverable: false,
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Full name (as on official documents)',
                        style: TextStyle(
                          color: AppColors.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          hintText: 'e.g. Ayesha Alvi',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        validator: (v) {
                          final s = (v ?? '').trim();
                          if (s.length < 2) return 'Enter at least 2 characters.';
                          if (!RegExp(r'[A-Za-z]').hasMatch(s)) {
                            return 'Please write your name in English letters (A to Z).';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Use the name you most identify with. Letters are converted to numbers (Pythagorean system).',
                        style: TextStyle(
                            color: AppColors.textMuted, fontSize: 11.5),
                      ),
                      const SizedBox(height: 22),
                      const Text(
                        'Birth date',
                        style: TextStyle(
                          color: AppColors.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _dateCtrl,
                        readOnly: true,
                        onTap: _pickDate,
                        decoration: const InputDecoration(
                          hintText: 'YYYY-MM-DD',
                          prefixIcon: Icon(Icons.calendar_today_outlined),
                          suffixIcon: Icon(Icons.edit_calendar),
                        ),
                        validator: (v) =>
                            (v == null || v.isEmpty) ? 'Pick a date.' : null,
                      ),
                      const SizedBox(height: 22),
                      if (_error != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.dangerTint,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(_error!,
                              style: const TextStyle(
                                  color: AppColors.danger, fontSize: 12.5)),
                        ),
                      GradientButton(
                        label: 'Calculate my numbers',
                        icon: Icons.auto_awesome,
                        onPressed: _saving ? null : _submit,
                        loading: _saving,
                        fullWidth: true,
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Your data stays private. Only you can see your numerology profile.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: AppColors.textMuted, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              )
                  .animate()
                  .fadeIn(delay: 150.ms, duration: 500.ms)
                  .slideY(begin: 0.1),
            ],
          ),
        ),
      ),
    );
  }
}
