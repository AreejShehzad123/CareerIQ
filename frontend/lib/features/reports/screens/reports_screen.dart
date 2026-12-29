import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/layout/app_card.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../download_helper.dart';
import '../report_models.dart';
import '../report_providers.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  bool _generating = false;
  String? _downloadingId;
  String? _deletingId;

  Future<void> _generate() async {
    if (_generating) return;
    setState(() => _generating = true);
    try {
      await ref.read(reportsRepositoryProvider).generate();
      ref.invalidate(myReportsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('New report generated.')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _download(ReportMetadata report) async {
    if (_downloadingId != null) return;
    setState(() => _downloadingId = report.id);
    final api = ref.read(apiClientProvider);
    try {
      final stamp = report.createdAt == null
          ? 'latest'
          : '${report.createdAt!.year}${report.createdAt!.month.toString().padLeft(2, '0')}${report.createdAt!.day.toString().padLeft(2, '0')}';
      await downloadReport(
        api: api,
        reportId: report.id,
        filename: 'careeriq-report-$stamp.pdf',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Download started.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _downloadingId = null);
    }
  }

  Future<void> _delete(ReportMetadata report) async {
    if (_deletingId != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this report?'),
        content: const Text('The PDF will be permanently removed.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _deletingId = report.id);
    try {
      await ref.read(reportsRepositoryProvider).delete(report.id);
      ref.invalidate(myReportsProvider);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _deletingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(myReportsProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(myReportsProvider),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Hero(onGenerate: _generating ? null : _generate, generating: _generating),
                const SizedBox(height: 18),
                const Text('Your reports',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                async.when(
                  data: (reports) {
                    if (reports.isEmpty) {
                      return const AppCard(
                        child: Text(
                          'No reports yet. Generate one when you are ready to share a snapshot of your results.',
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                      );
                    }
                    return Column(
                      children: [
                        for (final r in reports)
                          _ReportCard(
                            report: r,
                            isDownloading: _downloadingId == r.id,
                            isDeleting: _deletingId == r.id,
                            onDownload: () => _download(r),
                            onDelete: () => _delete(r),
                          ),
                      ],
                    );
                  },
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (e, _) => ErrorState(
                    message: e is ApiException ? e.message : e.toString(),
                    onRetry: () => ref.invalidate(myReportsProvider),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.onGenerate, required this.generating});
  final VoidCallback? onGenerate;
  final bool generating;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Personal career reports',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Colors.white, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
          const SizedBox(height: 4),
          const Text(
            'Generate a PDF snapshot of your profile, assessments, top matches, '
            'skill gaps, roadmaps and interview scores. Share it with a mentor or '
            'keep it for your own records.',
            style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onGenerate,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.primaryDark,
            ),
            icon: generating
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.picture_as_pdf_rounded),
            label: Text(generating ? 'Generating...' : 'Generate new report'),
          ),
        ],
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.report,
    required this.isDownloading,
    required this.isDeleting,
    required this.onDownload,
    required this.onDelete,
  });

  final ReportMetadata report;
  final bool isDownloading;
  final bool isDeleting;
  final VoidCallback onDownload;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final subtitleParts = <String>[
      '${report.assessmentsCompleted}/3 assessments',
      '${report.roadmapsCount} roadmaps',
      '${report.interviewsCount} interviews',
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primaryTint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.picture_as_pdf_rounded,
                  color: AppColors.primaryBright),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    report.createdAt == null
                        ? 'Report'
                        : _formatDate(report.createdAt!),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitleParts.join(' · '),
                      style: const TextStyle(color: AppColors.textSubtle, fontSize: 12)),
                  if (report.topTitle != null)
                    Text(
                      'Top match: ${report.topTitle} (${report.topOverall?.toStringAsFixed(0) ?? '-'}%)',
                      style:
                          const TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                  const SizedBox(height: 2),
                  Text(report.sizePretty,
                      style: const TextStyle(color: AppColors.textSubtle, fontSize: 11)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Delete',
              onPressed: isDeleting ? null : onDelete,
              icon: isDeleting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.delete_outline, color: AppColors.textSubtle),
            ),
            const SizedBox(width: 2),
            FilledButton.icon(
              onPressed: isDownloading ? null : onDownload,
              icon: isDownloading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2),
                    )
                  : const Icon(Icons.download_rounded, size: 18),
              label: Text(isDownloading ? 'Downloading' : 'Download'),
            ),
          ],
        ),
      ),
    );
  }

  static String _formatDate(DateTime d) {
    const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }
}
