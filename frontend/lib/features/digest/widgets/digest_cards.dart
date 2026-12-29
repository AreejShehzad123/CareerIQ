import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/open_website.dart';
import '../../../shared/widgets/glass_card.dart';
import '../digest_models.dart';
import '../digest_providers.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "2026-12-24" as "Thu, 24 Dec 2026".
String digestDate(String iso) {
  final d = DateTime.tryParse(iso);
  return d == null ? iso : '${_days[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]} ${d.year}';
}

/// A moment in the student's own time zone, as "24 Dec, 2:05 PM".
String digestTime(DateTime time) {
  final t = time.toLocal();
  final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final minute = '${t.minute}'.padLeft(2, '0');
  return '${t.day} ${_months[t.month - 1]}, $hour:$minute ${t.hour < 12 ? 'AM' : 'PM'}';
}

IconData tipIcon(String name) => switch (name) {
    'lightbulb' => Icons.lightbulb_outline,
    'schedule' => Icons.schedule,
    'psychology' => Icons.psychology_outlined,
    'edit_note' => Icons.edit_note,
    'chat' => Icons.chat_bubble_outline,
    'mic' => Icons.mic_none,
    'code' => Icons.code,
    'psychology_alt' => Icons.psychology_alt,
    'travel_explore' => Icons.travel_explore,
    'handshake' => Icons.handshake_outlined,
    'book' => Icons.menu_book_outlined,
    'visibility' => Icons.visibility_outlined,
    'flag' => Icons.flag_outlined,
    'attach_money' => Icons.payments_outlined,
    'trending_up' => Icons.trending_up,
    'bolt' => Icons.bolt,
    'quiz' => Icons.quiz_outlined,
    'insights' => Icons.insights,
    'grade' => Icons.star_outline,
    _ => Icons.lightbulb_outline,
  };

class DigestHero extends StatelessWidget {
  const DigestHero({super.key, required this.date, required this.updatedAt});
  final String date;
  final DateTime? updatedAt;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        gradient: AppGradients.aurora,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.35),
            blurRadius: 40,
            spreadRadius: -8,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.auto_stories, color: Colors.white, size: 26),
                    SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        'Daily Career Digest',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                        ),
                      ),
                    ),
                  ],
                ),
                Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      digestDate(date),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Fresh tips, a quote and a fact every day for your career journey.',
            style: TextStyle(color: Colors.white70, fontSize: 15),
          ),
          if (updatedAt != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.update, color: Colors.white70, size: 15),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Last updated: ${digestTime(updatedAt!)}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class TipOfDayCard extends StatelessWidget {
  const TipOfDayCard({super.key, required this.tip});
  final DigestTip tip;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        gradient: AppGradients.aurora,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'TIP OF THE DAY',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    _CategoryChip(tip.categoryLabel),
                  ],
                ),
              ),
              SaveTipButton(tip: tip),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  gradient: AppGradients.aurora,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.5),
                      blurRadius: 20,
                      spreadRadius: -2,
                    ),
                  ],
                ),
                child:
                    Icon(tipIcon(tip.icon), color: Colors.white, size: 28),
              )
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .scale(
                    begin: const Offset(1, 1),
                    end: const Offset(1.08, 1.08),
                    duration: 2000.ms,
                    curve: Curves.easeInOut,
                  ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tip.title,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.text,
                        letterSpacing: -0.4,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      tip.body,
                      style: const TextStyle(
                        fontSize: 15,
                        color: AppColors.textBody,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class TipRow extends StatelessWidget {
  const TipRow({super.key, required this.tip, this.label});
  final DigestTip tip;

  /// Shown above the title, e.g. for the tip of the student's own field.
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassCard(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.primaryTint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(tipIcon(tip.icon),
                  color: AppColors.primaryBright, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (label != null) ...[
                    Text(
                      label!,
                      style: const TextStyle(
                        color: AppColors.primaryBright,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 6,
                      children: [
                        Text(
                          tip.title,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.text,
                          ),
                        ),
                        if (label == null) _CategoryChip(tip.categoryLabel),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tip.body,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textMuted,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            SaveTipButton(tip: tip),
          ],
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.textMuted,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

/// The heart that saves a tip to the student's profile.
class SaveTipButton extends ConsumerWidget {
  const SaveTipButton({super.key, required this.tip});
  final DigestTip tip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedTipsProvider.select(
        (tips) => tips.valueOrNull?.any((t) => t.id == tip.id) ?? false));
    return IconButton(
      tooltip: saved ? 'Remove from saved tips' : 'Save tip',
      visualDensity: VisualDensity.compact,
      onPressed: () => _toggle(context, ref),
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
        child: Icon(
          saved ? Icons.favorite : Icons.favorite_border,
          key: ValueKey(saved),
          color: saved ? AppColors.pinkBright : AppColors.textMuted,
          size: 20,
        ),
      ),
    );
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(savedTipsProvider.notifier).toggle(tip);
    } catch (_) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Your saved tips could not be updated. Please try again.'),
        backgroundColor: AppColors.danger,
      ));
    }
  }
}

class QuoteCard extends StatelessWidget {
  const QuoteCard({super.key, required this.quote});
  final DailyText quote;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [
                    AppColors.pink,
                    AppColors.pinkBright,
                  ]),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.format_quote,
                    color: Colors.white, size: 20),
              ),
              const SizedBox(width: 10),
              const Text(
                'QUOTE OF THE DAY',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            '"${quote.body}"',
            style: const TextStyle(
              fontSize: 17,
              color: AppColors.text,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w600,
              height: 1.5,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            '— ${quote.author}',
            style: const TextStyle(
              color: AppColors.primaryBright,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          _SourceLine(
            text: quote.isLive ? 'Daily quote powered by ${quote.source}' : 'From the CareerIQ quote collection',
            url: quote.sourceUrl,
          ),
        ],
      ),
    );
  }
}

class FactCard extends StatelessWidget {
  const FactCard({super.key, required this.fact});
  final DailyText fact;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [
                    AppColors.accent,
                    AppColors.accentDeep,
                  ]),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.lightbulb_circle_outlined,
                    color: Colors.white, size: 20),
              ),
              const SizedBox(width: 10),
              const Text(
                'DID YOU KNOW?',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            fact.body,
            style: const TextStyle(
              fontSize: 15,
              color: AppColors.text,
              height: 1.6,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          _SourceLine(
            text: fact.isLive ? 'Daily fact from ${fact.source}' : 'From the CareerIQ fact collection',
            url: fact.sourceUrl,
          ),
        ],
      ),
    );
  }
}

/// Where a quote or fact comes from; a link if the source has a website.
class _SourceLine extends StatelessWidget {
  const _SourceLine({required this.text, required this.url});
  final String text;
  final String url;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      text,
      style: TextStyle(
        color: AppColors.textMuted,
        fontSize: 11.5,
        decoration: url.isEmpty ? null : TextDecoration.underline,
        decorationColor: AppColors.textMuted,
      ),
    );
    if (url.isEmpty) return label;
    return Semantics(
      link: true,
      child: InkWell(onTap: () => openWebsite(context, url), child: label),
    );
  }
}

/// Says where today's content really came from.
class DigestSources extends StatelessWidget {
  const DigestSources({super.key, required this.quote, required this.fact});
  final DailyText? quote;
  final DailyText? fact;

  @override
  Widget build(BuildContext context) {
    final lines = [
      if (quote != null)
        quote!.isLive
            ? '${quote!.source} API (daily quotes)'
            : 'CareerIQ quote collection (the live quote service is not available right now)',
      if (fact != null)
        fact!.isLive
            ? '${fact!.source} API (facts)'
            : 'CareerIQ fact collection (the live fact service is not available right now)',
      'CareerIQ curated tips (rotating daily)',
    ];
    const style = TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.6);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 16, color: AppColors.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Daily content powered by:', style: style.copyWith(fontWeight: FontWeight.w700)),
                for (final line in lines) Text('•  $line', style: style),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
