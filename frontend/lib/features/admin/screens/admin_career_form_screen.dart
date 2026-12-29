import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/app_card.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../admin_models.dart';
import '../admin_providers.dart';

const _types = [
  'INTJ', 'INTP', 'ENTJ', 'ENTP', 'INFJ', 'INFP', 'ENFJ', 'ENFP', //
  'ISTJ', 'ISFJ', 'ESTJ', 'ESFJ', 'ISTP', 'ISFP', 'ESTP', 'ESFP',
];
const _outlooks = ['High', 'Medium', 'Stable', 'Varies'];

/// Adds a career, or edits the one named by [slug].
class AdminCareerFormScreen extends ConsumerWidget {
  const AdminCareerFormScreen({super.key, this.slug});
  final String? slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(careerFormDataProvider(slug));
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => context.go('/admin/careers'),
                  icon: const Icon(Icons.arrow_back, size: 18),
                  label: const Text('Career catalog'),
                ),
              ),
              const SizedBox(height: 8),
              Text(slug == null ? 'Add a career' : 'Edit career',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text('Saved rankings are calculated again when students next open their matches.',
                  style: TextStyle(color: AppColors.textMuted)),
              const SizedBox(height: 18),
              data.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => ErrorState(
                  message: e.toString(),
                  onRetry: () => ref.invalidate(careerFormDataProvider(slug)),
                ),
                data: (d) => _CareerForm(data: d),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CareerForm extends ConsumerStatefulWidget {
  const _CareerForm({required this.data});
  final CareerFormData data;

  @override
  ConsumerState<_CareerForm> createState() => _CareerFormState();
}

class _CareerFormState extends ConsumerState<_CareerForm> {
  final _formKey = GlobalKey<FormState>();
  late final AdminCareer? _old = widget.data.career;
  late final _title = TextEditingController(text: _old?.title);
  late final _field = TextEditingController(text: _old?.field);
  late final _description = TextEditingController(text: _old?.description);
  late final _riasec = TextEditingController(text: _old?.riasec);
  late final _sectors = TextEditingController(text: _old?.sectors.join(', '));
  late final Set<String> _mbti = {...?_old?.mbtiFit};
  late final Map<String, int> _skills = {...?_old?.requiredSkills};
  late String _outlook = _outlooks.contains(_old?.growthOutlook) ? _old!.growthOutlook! : 'Medium';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_title, _field, _description, _riasec, _sectors]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final valid = _formKey.currentState?.validate() ?? false;
    final missing = _mbti.isEmpty
        ? 'Choose at least one personality type.'
        : _skills.isEmpty
            ? 'Add at least one skill.'
            : null;
    setState(() => _error = missing);
    if (!valid || missing != null) return;

    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final title = _title.text.trim();
    try {
      await ref.read(adminRepositoryProvider).saveCareer(
        slug: _old?.slug,
        values: {
          'title': title,
          'field': _field.text.trim(),
          'description': _description.text.trim(),
          'riasec': _riasec.text.trim().toUpperCase(),
          'mbti_fit': [for (final t in _types) if (_mbti.contains(t)) t],
          'sectors': [
            for (final s in _sectors.text.split(','))
              if (s.trim().isNotEmpty) s.trim(),
          ],
          'growth_outlook': _outlook,
          'required_skills': _skills,
        },
      );
      ref.invalidate(platformStatsProvider);
      messenger.showSnackBar(SnackBar(content: Text('$title was saved.')));
      if (mounted) context.go('/admin/careers');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = [e.message, ...e.fieldErrors.values].join(' ');
      });
    }
  }

  String? _required(String? v) => (v ?? '').trim().length < 2 ? 'Please fill this in.' : null;

  String? _threeLetters(String? v) {
    final code = (v ?? '').trim().toUpperCase();
    return RegExp(r'^[RIASEC]{3}$').hasMatch(code) && code.split('').toSet().length == 3
        ? null
        : 'Three different letters of R, I, A, S, E and C.';
  }

  static const _heading = TextStyle(fontWeight: FontWeight.w800, fontSize: 15);
  static const _hint = TextStyle(color: AppColors.textMuted, fontSize: 12.5);

  @override
  Widget build(BuildContext context) {
    final names = widget.data.skillNames;
    final free = names.keys.where((id) => !_skills.containsKey(id)).toList();
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _title,
                  maxLength: 120,
                  validator: _required,
                  decoration: const InputDecoration(labelText: 'Title', counterText: ''),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _field,
                  maxLength: 80,
                  validator: _required,
                  decoration: const InputDecoration(labelText: 'Field', counterText: ''),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final f in widget.data.fields)
                      ActionChip(label: Text(f), onPressed: () => setState(() => _field.text = f)),
                  ],
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _description,
                  maxLength: 600,
                  minLines: 2,
                  maxLines: 5,
                  validator: _required,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _sectors,
                  decoration: const InputDecoration(
                      labelText: 'Where people work', hintText: 'Hospitals, Clinics, NGOs'),
                ),
                const SizedBox(height: 16),
                const Text('Growth outlook', style: _hint),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final o in _outlooks)
                      ChoiceChip(
                        label: Text(o),
                        selected: _outlook == o,
                        onSelected: (_) => setState(() => _outlook = o),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Who it suits', style: _heading),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _riasec,
                  maxLength: 3,
                  textCapitalization: TextCapitalization.characters,
                  validator: _threeLetters,
                  decoration: const InputDecoration(
                      labelText: 'Interest code (RIASEC)', hintText: 'IRC', counterText: ''),
                ),
                const SizedBox(height: 14),
                const Text('Personality types', style: _hint),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final t in _types)
                      FilterChip(
                        label: Text(t),
                        selected: _mbti.contains(t),
                        onSelected: (on) => setState(() => on ? _mbti.add(t) : _mbti.remove(t)),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Needed skills', style: _heading),
                const SizedBox(height: 4),
                const Text('Level 1 is basic, level 5 is expert.', style: _hint),
                const SizedBox(height: 10),
                for (final entry in _skills.entries.toList())
                  _SkillRow(
                    name: names[entry.key] ?? entry.key,
                    level: entry.value,
                    onLevel: (v) => setState(() => _skills[entry.key] = v),
                    onRemove: () => setState(() => _skills.remove(entry.key)),
                  ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: PopupMenuButton<String>(
                    tooltip: 'Add a skill',
                    enabled: free.isNotEmpty,
                    constraints: const BoxConstraints(maxHeight: 360),
                    onSelected: (id) => setState(() => _skills[id] = 3),
                    itemBuilder: (_) => [
                      for (final id in free) PopupMenuItem(value: id, child: Text(names[id]!)),
                    ],
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add, size: 18, color: AppColors.primaryBright),
                          SizedBox(width: 6),
                          Text('Add a skill',
                              style: TextStyle(color: AppColors.primaryBright, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(_error!, style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.save_outlined, size: 18),
            label: Text(_saving ? 'Saving...' : 'Save career'),
          ),
        ],
      ),
    );
  }
}

class _SkillRow extends StatelessWidget {
  const _SkillRow({required this.name, required this.level, required this.onLevel, required this.onRemove});
  final String name;
  final int level;
  final ValueChanged<int> onLevel;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
        // On the narrowest phones the stars shrink a little instead of running off the card.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  tooltip: 'Level $i',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                  padding: EdgeInsets.zero,
                  onPressed: () => onLevel(i),
                  icon: Icon(i <= level ? Icons.star_rounded : Icons.star_outline_rounded,
                      size: 20, color: i <= level ? AppColors.warning : AppColors.textSubtle),
                ),
              IconButton(
                tooltip: 'Remove $name',
                visualDensity: VisualDensity.compact,
                onPressed: onRemove,
                icon: const Icon(Icons.close, size: 18, color: AppColors.textSubtle),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
