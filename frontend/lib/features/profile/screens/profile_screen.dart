import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/layout/app_card.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/widgets/auth_form_fields.dart';
import '../profile_models.dart';
import '../profile_providers.dart';

const _educationLevels = {
  'matric': 'Matric / O-Levels',
  'intermediate': 'Intermediate / A-Levels',
  'undergraduate': 'Undergraduate',
  'graduate': 'Graduate',
  'postgraduate': 'Postgraduate',
  'other': 'Other',
};

const _genders = {
  'female': 'Female',
  'male': 'Male',
  'non_binary': 'Non-binary',
  'prefer_not_to_say': 'Prefer not to say',
};

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myProfileProvider);
    return async.when(
      data: (profile) => _ProfileEditor(profile: profile),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorState(message: e.toString(), onRetry: () => ref.invalidate(myProfileProvider)),
    );
  }
}

class _ProfileEditor extends ConsumerStatefulWidget {
  const _ProfileEditor({required this.profile});
  final UserProfile profile;

  @override
  ConsumerState<_ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends ConsumerState<_ProfileEditor> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _fullName;
  late final TextEditingController _fieldOfStudy;
  late final TextEditingController _phone;
  late final TextEditingController _city;
  late final TextEditingController _country;
  late final TextEditingController _bio;
  late String _educationLevel;
  String? _gender;
  DateTime? _dob;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _fullName = TextEditingController(text: widget.profile.fullName);
    _fieldOfStudy = TextEditingController(text: widget.profile.fieldOfStudy);
    _phone = TextEditingController(text: widget.profile.phone ?? '');
    _city = TextEditingController(text: widget.profile.city ?? '');
    _country = TextEditingController(text: widget.profile.country ?? '');
    _bio = TextEditingController(text: widget.profile.bio ?? '');
    _educationLevel = widget.profile.educationLevel;
    _gender = widget.profile.gender;
    _dob = widget.profile.dateOfBirth;
  }

  @override
  void dispose() {
    _fullName.dispose();
    _fieldOfStudy.dispose();
    _phone.dispose();
    _city.dispose();
    _country.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 20, 1, 1),
      firstDate: DateTime(1950),
      lastDate: now,
    );
    if (picked != null) setState(() => _dob = picked);
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final patch = <String, dynamic>{
        'full_name': _fullName.text.trim(),
        'education_level': _educationLevel,
        'field_of_study': _fieldOfStudy.text.trim(),
        'phone': _phone.text.trim(),
        'gender': _gender,
        'city': _city.text.trim(),
        'country': _country.text.trim(),
        'bio': _bio.text.trim(),
      };
      if (_dob != null) {
        patch['date_of_birth'] =
            '${_dob!.year.toString().padLeft(4, '0')}-${_dob!.month.toString().padLeft(2, '0')}-${_dob!.day.toString().padLeft(2, '0')}';
      }
      await ref.read(profileRepositoryProvider).updateMyProfile(patch);
      ref.invalidate(myProfileProvider);
      ref.invalidate(myDashboardProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated.')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('My profile',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              const Text('Keep this up to date — your profile helps shape your recommendations.',
                  style: TextStyle(color: AppColors.textMuted)),
              const SizedBox(height: 20),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionTitle('Account'),
                    _ReadOnlyRow(label: 'Email', value: widget.profile.email),
                    const SizedBox(height: 6),
                    _ReadOnlyRow(label: 'Role', value: widget.profile.role),
                    const SizedBox(height: 20),
                    _sectionTitle('Personal details'),
                    AuthTextField(
                      controller: _fullName,
                      label: 'Full name',
                      prefixIcon: Icons.person_outline,
                      validator: AuthValidators.fullName,
                      enabled: !_saving,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: AuthTextField(
                            controller: _phone,
                            label: 'Phone (optional)',
                            prefixIcon: Icons.phone_outlined,
                            keyboardType: TextInputType.phone,
                            enabled: !_saving,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: InkWell(
                            onTap: _saving ? null : _pickDob,
                            borderRadius: BorderRadius.circular(10),
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Date of birth',
                                prefixIcon: Icon(Icons.cake_outlined, size: 20),
                              ),
                              child: Text(_dob == null ? 'Select date' : _formatDate(_dob!)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      value: _gender,
                      decoration: const InputDecoration(
                        labelText: 'Gender (optional)',
                        prefixIcon: Icon(Icons.wc_outlined, size: 20),
                      ),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('Select')),
                        ..._genders.entries
                            .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))),
                      ],
                      onChanged: _saving ? null : (v) => setState(() => _gender = v),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: AuthTextField(
                            controller: _city,
                            label: 'City',
                            prefixIcon: Icons.location_city_outlined,
                            enabled: !_saving,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: AuthTextField(
                            controller: _country,
                            label: 'Country',
                            prefixIcon: Icons.public_outlined,
                            enabled: !_saving,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _sectionTitle('Education'),
                    DropdownButtonFormField<String>(
                      value: _educationLevel,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Education level',
                        prefixIcon: Icon(Icons.school_outlined, size: 20),
                      ),
                      items: _educationLevels.entries
                          .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                          .toList(),
                      onChanged: _saving ? null : (v) => setState(() => _educationLevel = v ?? 'other'),
                    ),
                    const SizedBox(height: 14),
                    AuthTextField(
                      controller: _fieldOfStudy,
                      label: 'Field of study',
                      prefixIcon: Icons.menu_book_outlined,
                      enabled: !_saving,
                    ),
                    const SizedBox(height: 20),
                    _sectionTitle('About you'),
                    TextFormField(
                      controller: _bio,
                      enabled: !_saving,
                      maxLines: 4,
                      maxLength: 500,
                      decoration: const InputDecoration(
                        labelText: 'Short bio (optional)',
                        hintText: 'A sentence or two about your interests and goals.',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        FilledButton(
                          onPressed: _saving ? null : _save,
                          child: _saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                )
                              : const Text('Save changes'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String s) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(s.toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: AppColors.textSubtle,
            )),
      );

  String _formatDate(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }
}

class _ReadOnlyRow extends StatelessWidget {
  const _ReadOnlyRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(label, style: const TextStyle(color: AppColors.textSubtle)),
          ),
          Expanded(
              child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}
