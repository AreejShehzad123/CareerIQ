/// Models for the ranked career recommendations and their explanations.
library;

class ComponentScores {
  const ComponentScores({this.skills, this.personality, this.interests, this.interview});
  final double? skills;
  final double? personality;
  final double? interests;
  final double? interview;

  factory ComponentScores.fromJson(Map<String, dynamic> json) {
    double? asD(dynamic v) => v is num ? v.toDouble() : null;
    return ComponentScores(
      skills: asD(json['skills']),
      personality: asD(json['personality']),
      interests: asD(json['interests']),
      interview: asD(json['interview']),
    );
  }
}

/// Explanation details for one component (skills / personality / interests / interview).
/// Kept as a loose map because each component carries different fields.
class ComponentDetail {
  const ComponentDetail(this.data);
  final Map<String, dynamic> data;
}

class CareerMatch {
  const CareerMatch({
    required this.slug,
    required this.title,
    required this.field,
    required this.description,
    required this.overall,
    required this.components,
    required this.normalisedWeights,
    required this.details,
    this.growthOutlook,
    this.sectors = const [],
  });

  final String slug;
  final String title;
  final String field;
  final String description;
  final double overall;
  final ComponentScores components;
  final Map<String, double> normalisedWeights;
  final Map<String, ComponentDetail> details;
  final String? growthOutlook;
  final List<String> sectors;

  /// Short label, e.g. "Excellent match", shown next to the percentage.
  String get label {
    if (overall >= 80) return 'Excellent match';
    if (overall >= 65) return 'Strong match';
    if (overall >= 50) return 'Good match';
    if (overall >= 35) return 'Partial match';
    return 'Weak match';
  }

  factory CareerMatch.fromJson(Map<String, dynamic> json) {
    final weights = <String, double>{};
    (json['normalised_weights'] as Map? ?? {}).forEach((k, v) {
      if (v is num) weights[k.toString()] = v.toDouble();
    });
    final details = <String, ComponentDetail>{};
    (json['details'] as Map? ?? {}).forEach((k, v) {
      if (v is Map) {
        details[k.toString()] = ComponentDetail(v.cast<String, dynamic>());
      }
    });
    return CareerMatch(
      slug: (json['slug'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      field: (json['field'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      overall: (json['overall'] as num?)?.toDouble() ?? 0,
      components: ComponentScores.fromJson(
          (json['components'] as Map? ?? {}).cast<String, dynamic>()),
      normalisedWeights: weights,
      details: details,
      growthOutlook: json['growth_outlook']?.toString(),
      sectors: (json['sectors'] as List? ?? [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class RecommendationsResponse {
  const RecommendationsResponse({
    required this.status,
    required this.total,
    required this.items,
    required this.componentsUsed,
    this.message,
    this.generatedAt,
  });

  final String status; // ready | needs_assessments
  final int total;
  final List<CareerMatch> items;
  final List<String> componentsUsed;
  final String? message;
  final DateTime? generatedAt;

  bool get isReady => status == 'ready';
  bool get needsAssessments => status == 'needs_assessments';

  factory RecommendationsResponse.fromJson(Map<String, dynamic> json) {
    DateTime? parse(dynamic v) {
      if (v == null) return null;
      try {
        return DateTime.parse(v.toString());
      } catch (_) {
        return null;
      }
    }

    final items = (json['items'] as List? ?? [])
        .whereType<Map>()
        .map((e) => CareerMatch.fromJson(e.cast<String, dynamic>()))
        .toList();
    return RecommendationsResponse(
      status: (json['status'] ?? 'ready').toString(),
      total: (json['total'] as num?)?.toInt() ?? items.length,
      items: items,
      componentsUsed: (json['components_used'] as List? ?? [])
          .map((e) => e.toString())
          .toList(),
      message: json['message']?.toString(),
      generatedAt: parse(json['generated_at']),
    );
  }
}
