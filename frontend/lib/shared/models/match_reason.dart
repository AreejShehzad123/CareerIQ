/// One line of "Why this match?".
class MatchReason {
  MatchReason({
    required this.text,
    required this.points,
    required this.maxPoints,
    required this.matched,
  });
  final String text;
  final num points;
  final num maxPoints;
  final bool matched;

  factory MatchReason.fromJson(Map<String, dynamic> j) => MatchReason(
        text: j['text'] as String? ?? '',
        points: j['points'] as num? ?? 0,
        maxPoints: j['max_points'] as num? ?? 0,
        matched: (j['matched'] as bool?) ?? false,
      );
}
