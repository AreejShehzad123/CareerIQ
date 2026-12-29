import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/open_website.dart';
import '../../../shared/save_pdf.dart';
import '../../../shared/share_text.dart';
import '../../../shared/widgets/glass_card.dart';
import '../achievements_models.dart';
import '../achievements_providers.dart';
import '../certificate_pdf.dart';
import 'progress_cards.dart';

class CertificatesSection extends StatelessWidget {
  const CertificatesSection({super.key, required this.certificates});
  final List<Certificate> certificates;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        const gap = 14.0;
        final columns = box.maxWidth >= 1000 ? 4 : (box.maxWidth >= 560 ? 2 : 1);
        final width = (box.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final c in certificates)
              SizedBox(width: width, child: _CertificateCard(key: ValueKey(c.type), certificate: c)),
          ],
        );
      });
}

class _CertificateCard extends ConsumerStatefulWidget {
  const _CertificateCard({super.key, required this.certificate});
  final Certificate certificate;

  @override
  ConsumerState<_CertificateCard> createState() => _CertificateCardState();
}

class _CertificateCardState extends ConsumerState<_CertificateCard> {
  bool _working = false;

  Future<void> _download() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _working = true);
    try {
      final bytes = await buildCertificatePdf(widget.certificate);
      await ref.read(savePdfProvider)(bytes, widget.certificate.filename);
      messenger.showSnackBar(const SnackBar(content: Text('Your certificate is ready.')));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(
        content: Text('The certificate could not be created. Please try again.'),
        backgroundColor: AppColors.danger,
      ));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _addToLinkedIn() {
    trackActivity(ref.read(apiClientProvider), 'certificate_share', item: widget.certificate.type);
    openWebsite(context, widget.certificate.linkedInUrl.toString());
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.certificate;
    const gold = Color(0xFFF59E0B);
    return GlassCard(
      padding: const EdgeInsets.all(18),
      hoverable: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(c.earned ? Icons.workspace_premium : Icons.lock_outline,
              color: c.earned ? gold : AppColors.textMuted, size: 30),
          const SizedBox(height: 10),
          Text(c.title,
              style: TextStyle(
                  color: c.earned ? AppColors.text : AppColors.textMuted, fontSize: 14.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          if (c.earned) ...[
            Text('Issued on ${c.issuedText}', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _working ? null : _download,
                icon: const Icon(Icons.download_rounded, size: 18),
                label: Text(_working ? 'Creating...' : 'Download PDF'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _addToLinkedIn,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add to LinkedIn'),
              ),
            ),
            if (c.verifyUrl.isNotEmpty) ...[
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: () => shareText(context, c.verifyUrl),
                  icon: const Icon(Icons.verified_outlined, size: 18),
                  label: const Text('Copy check link'),
                ),
              ),
            ],
          ] else ...[
            Text('${c.progress.current} of ${c.progress.target}',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
            const SizedBox(height: 10),
            ProgressLine(c.progress.fraction),
          ],
        ],
      ),
    );
  }
}
