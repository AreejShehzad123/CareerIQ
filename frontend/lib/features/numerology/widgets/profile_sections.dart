import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/expanded_when.dart';
import '../numerology_models.dart';
import 'mystic.dart';

const _heading =
    TextStyle(color: mysticGold, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.1);
const _title = TextStyle(color: AppColors.text, fontSize: 17, fontWeight: FontWeight.w800);
const _label = TextStyle(color: mysticGold, fontSize: 13, fontWeight: FontWeight.w800);
const _body = TextStyle(color: AppColors.textBody, fontSize: 13.5, height: 1.55);
const _muted = TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.5);

/// As many equal columns as fit.
class _Columns extends StatelessWidget {
  const _Columns({required this.minWidth, required this.max, required this.children});
  final double minWidth;
  final int max;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        const gap = 14.0;
        final columns = ((box.maxWidth + gap) / (minWidth + gap)).floor().clamp(1, max);
        final width = (box.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [for (final c in children) SizedBox(width: width, child: c)],
        );
      });
}

class _Bullets extends StatelessWidget {
  const _Bullets(this.title, this.items, this.icon, this.color);
  final String title;
  final List<String> items;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title.toUpperCase(), style: _heading),
          const SizedBox(height: 6),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Icon(icon, size: 14, color: color)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(item, style: _body)),
                ],
              ),
            ),
        ],
      );
}

const _icons = {
  'life_path': '🎂',
  'destiny': '💫',
  'soul_urge': '❤️',
  'personality': '👤',
  'birthday': '📅',
};

class NumbersGrid extends StatelessWidget {
  const NumbersGrid({super.key, required this.numbers});
  final List<ProfileNumber> numbers;

  @override
  Widget build(BuildContext context) => _Columns(
        minWidth: 320,
        max: 3,
        children: [for (final n in numbers) _NumberCard(key: ValueKey(n.key), n: n)],
      );
}

class _NumberCard extends StatefulWidget {
  const _NumberCard({super.key, required this.n});
  final ProfileNumber n;

  @override
  State<_NumberCard> createState() => _NumberCardState();
}

class _NumberCardState extends State<_NumberCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final n = widget.n;
    final m = n.meaning;
    return MysticCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              NumberMedal(text: n.number == null ? '–' : '${n.number}'),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${_icons[n.key] ?? ''} ${n.label} Number', style: _label),
                    const SizedBox(height: 2),
                    Text(n.number == null ? 'No number' : m.title, style: _title),
                    if (m.isMaster) const Text('Master number', style: _muted),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(n.about, style: _muted.copyWith(fontStyle: FontStyle.italic)),
          const SizedBox(height: 6),
          if (n.number == null)
            const Text('Your name has no letters of this kind, so this number is left out.',
                style: _body)
          else ...[
            Text(m.meaning, style: _body),
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              alignment: Alignment.topCenter,
              curve: Curves.easeOut,
              child: _open ? _Details(n: n) : const SizedBox(width: double.infinity),
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () => setState(() => _open = !_open),
              style: TextButton.styleFrom(foregroundColor: mysticGold, padding: EdgeInsets.zero),
              icon: Icon(_open ? Icons.expand_less : Icons.expand_more, size: 20),
              label: Text(_open ? 'Show less' : 'Show more'),
            ),
          ],
        ],
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.n});
  final ProfileNumber n;

  @override
  Widget build(BuildContext context) {
    final m = n.meaning;
    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          const Text('PERSONALITY TRAITS', style: _heading),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final k in m.keywords) MysticChip(k)]),
          const SizedBox(height: 16),
          _Bullets('Strengths', m.strengths, Icons.check_circle, AppColors.success),
          const SizedBox(height: 12),
          _Bullets('Challenges', m.challenges, Icons.change_history, AppColors.warning),
          const SizedBox(height: 12),
          const Text('LIFE GUIDANCE', style: _heading),
          const SizedBox(height: 6),
          Text(m.guidance, style: _body),
          const SizedBox(height: 14),
          const Text('HOW IT IS CALCULATED', style: _heading),
          const SizedBox(height: 6),
          Text('${n.source}: ${n.calculation}', style: _muted),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => context.go('/numerology/number/${n.number}'),
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            child: Text('All about number ${n.number}'),
          ),
        ],
      ),
    );
  }
}

class CareersSection extends StatelessWidget {
  const CareersSection({super.key, required this.careers});
  final AlignedCareers careers;

  @override
  Widget build(BuildContext context) => MysticCard(
        child: LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth >= 760;
          return Flex(
            direction: wide ? Axis.horizontal : Axis.vertical,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExpandedWhen(
                wide: wide,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('TOP ${careers.top.length} SUGGESTED CAREERS', style: _heading),
                    const SizedBox(height: 10),
                    for (final (i, c) in careers.top.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            NumberMedal(text: '${i + 1}', size: 34),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(c.title, style: _title.copyWith(fontSize: 15)),
                                  Text('Matches your ${c.matches.join(' and ')}', style: _muted),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(width: wide ? 28 : 0, height: wide ? 0 : 12),
              ExpandedWhen(
                wide: wide,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('WHY THESE MATCH YOUR NUMBERS', style: _heading),
                    const SizedBox(height: 8),
                    for (final w in careers.why)
                      Padding(
                          padding: const EdgeInsets.only(bottom: 8), child: Text(w, style: _body)),
                    if (careers.complementary.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      const Text('ALSO SUGGESTED BY YOUR DESTINY NUMBER', style: _heading),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [for (final c in careers.complementary) MysticChip(c)],
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text('Note: ${careers.note}', style: _muted),
                    TextButton(
                      onPressed: () => context.go('/careers'),
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      child: const Text('See my assessment-based career matches'),
                    ),
                  ],
                ),
              ),
            ],
          );
        }),
      );
}

class LuckySection extends StatelessWidget {
  const LuckySection({super.key, required this.lucky});
  final LuckyFeatures lucky;

  @override
  Widget build(BuildContext context) => _Columns(
        minWidth: 240,
        max: 4,
        children: [
          _card('🌟 Lucky Numbers', [for (final n in lucky.numbers) MysticChip('$n')]),
          _card('🎨 Lucky Colors',
              [for (final c in lucky.colors) MysticChip(c.name, swatch: Color(c.value))]),
          _card('💎 Lucky Gemstones', [for (final g in lucky.gemstones) MysticChip(g)]),
          _card('📆 Lucky Days', [for (final d in lucky.days) MysticChip(d)]),
        ],
      );

  Widget _card(String title, List<Widget> chips) => MysticCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: _title.copyWith(fontSize: 14.5)),
            const SizedBox(height: 12),
            Wrap(spacing: 7, runSpacing: 7, children: chips),
          ],
        ),
      );
}

class PersonalYearSection extends StatefulWidget {
  const PersonalYearSection({super.key, required this.years});
  final List<PersonalYear> years;

  @override
  State<PersonalYearSection> createState() => _PersonalYearSectionState();
}

class _PersonalYearSectionState extends State<PersonalYearSection> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    if (widget.years.isEmpty) return const SizedBox.shrink();
    final y = widget.years[_selected.clamp(0, widget.years.length - 1)];
    return MysticCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, year) in widget.years.indexed)
                ChoiceChip(
                  label: Text('${year.year}'),
                  selected: i == _selected,
                  onSelected: (_) => setState(() => _selected = i),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              NumberMedal(text: '${y.number}'),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Personal Year ${y.number} in ${y.year}', style: _label),
                    const SizedBox(height: 2),
                    Text(y.theme, style: _title),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(y.summary, style: _body),
          const SizedBox(height: 16),
          _Columns(minWidth: 280, max: 2, children: [
            _Bullets('Opportunities', y.opportunities, Icons.auto_awesome, mysticGold),
            _Bullets('Challenges', y.challenges, Icons.change_history, AppColors.warning),
          ]),
        ],
      ),
    );
  }
}
