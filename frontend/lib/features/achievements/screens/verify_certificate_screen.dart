import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/widgets/auth_scaffold.dart';
import '../achievements_models.dart';

/// Null if CareerIQ never issued a certificate with this ID.
final certificateCheckProvider = FutureProvider.autoDispose.family<Certificate?, String>((ref, id) async {
  try {
    final res = await ref.watch(apiClientProvider).getJson('/achievements/verify/${Uri.encodeComponent(id)}');
    return Certificate.fromJson({...res, 'earned': true});
  } on ApiException catch (e) {
    if (e.statusCode == 404) return null;
    rethrow;
  }
});

/// Public page: anyone who was shown a certificate can check its ID, without an account.
class VerifyCertificateScreen extends StatefulWidget {
  const VerifyCertificateScreen({super.key, this.credentialId = ''});
  final String credentialId;

  @override
  State<VerifyCertificateScreen> createState() => _VerifyCertificateScreenState();
}

class _VerifyCertificateScreenState extends State<VerifyCertificateScreen> {
  late final _id = TextEditingController(text: widget.credentialId);

  @override
  void didUpdateWidget(VerifyCertificateScreen old) {
    super.didUpdateWidget(old);
    if (old.credentialId != widget.credentialId) _id.text = widget.credentialId;
  }

  @override
  void dispose() {
    _id.dispose();
    super.dispose();
  }

  void _check() {
    final id = _id.text.trim().toUpperCase();
    if (id.isNotEmpty) context.go('/verify/${Uri.encodeComponent(id)}');
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Check a certificate',
      subtitle: 'Enter the credential ID printed on a CareerIQ certificate.',
      footer: TextButton(onPressed: () => context.go('/'), child: const Text('Go to CareerIQ')),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _id,
            onSubmitted: (_) => _check(),
            decoration: const InputDecoration(
              labelText: 'Credential ID',
              hintText: 'CIQ-0123456789',
              prefixIcon: Icon(Icons.verified_outlined),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(onPressed: _check, child: const Text('Check')),
          if (widget.credentialId.isNotEmpty) ...[
            const SizedBox(height: 22),
            _Result(id: widget.credentialId),
          ],
        ],
      ),
    );
  }
}

class _Result extends ConsumerWidget {
  const _Result({required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(certificateCheckProvider(id)).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => _Box(
            color: AppColors.warning,
            icon: Icons.cloud_off_outlined,
            title: 'The ID could not be checked',
            lines: [e.toString()],
          ),
          data: (c) => c == null
              ? _Box(
                  color: AppColors.danger,
                  icon: Icons.cancel_outlined,
                  title: 'Not a CareerIQ certificate',
                  lines: ['No certificate with the ID $id was issued.'],
                )
              : _Box(
                  color: AppColors.success,
                  icon: Icons.check_circle_outline,
                  title: 'Genuine certificate',
                  lines: [
                    c.name,
                    '${c.title}, for ${c.achievement}.',
                    'Issued on ${c.issuedText}',
                    'ID: ${c.credentialId}',
                  ],
                ),
        );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.color, required this.icon, required this.title, required this.lines});
  final Color color;
  final IconData icon;
  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(color: color, fontSize: 15, fontWeight: FontWeight.w800)),
                for (final line in lines) ...[
                  const SizedBox(height: 6),
                  Text(line, style: const TextStyle(color: AppColors.textBody, fontSize: 13.5, height: 1.4)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
