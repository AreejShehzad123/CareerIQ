/// Models for skill gap analysis and learning roadmaps.
library;

class GapItem {
  const GapItem({
    required this.skillId,
    required this.name,
    required this.type,
    required this.category,
    required this.userLevel,
    required this.requiredLevel,
    required this.gap,
    required this.coverage,
    required this.priority,
  });

  final String skillId;
  final String name;
  final String type;
  final String category;
  final int userLevel;
  final int requiredLevel;
  final int gap;
  final double coverage;
  final String priority; // high | medium | low

  factory GapItem.fromJson(Map<String, dynamic> json) => GapItem(
        skillId: (json['skill_id'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        type: (json['type'] ?? '').toString(),
        category: (json['category'] ?? '').toString(),
        userLevel: (json['user_level'] as num?)?.toInt() ?? 0,
        requiredLevel: (json['required_level'] as num?)?.toInt() ?? 0,
        gap: (json['gap'] as num?)?.toInt() ?? 0,
        coverage: (json['coverage'] as num?)?.toDouble() ?? 0,
        priority: (json['priority'] ?? 'low').toString(),
      );
}

class GapAnalysis {
  const GapAnalysis({
    required this.careerSlug,
    required this.careerTitle,
    required this.careerField,
    required this.overallCoverage,
    required this.items,
    required this.hasSkillsAssessment,
  });

  final String careerSlug;
  final String careerTitle;
  final String careerField;
  final double overallCoverage;
  final List<GapItem> items;
  final bool hasSkillsAssessment;

  factory GapAnalysis.fromJson(Map<String, dynamic> json) {
    final career = (json['career'] as Map?)?.cast<String, dynamic>() ?? {};
    final items = (json['items'] as List? ?? [])
        .whereType<Map>()
        .map((e) => GapItem.fromJson(e.cast<String, dynamic>()))
        .toList();
    return GapAnalysis(
      careerSlug: (career['slug'] ?? '').toString(),
      careerTitle: (career['title'] ?? '').toString(),
      careerField: (career['field'] ?? '').toString(),
      overallCoverage: (json['overall_coverage'] as num?)?.toDouble() ?? 0,
      items: items,
      hasSkillsAssessment: json['has_skills_assessment'] == true,
    );
  }
}

class RoadmapStep {
  const RoadmapStep({
    required this.id,
    required this.order,
    required this.skillId,
    required this.skillName,
    required this.type,
    required this.title,
    required this.description,
    required this.durationWeeks,
    required this.completed,
  });

  final String id;
  final int order;
  final String skillId;
  final String skillName;
  final String type;
  final String title;
  final String description;
  final int durationWeeks;
  final bool completed;

  factory RoadmapStep.fromJson(Map<String, dynamic> json) => RoadmapStep(
        id: (json['id'] ?? '').toString(),
        order: (json['order'] as num?)?.toInt() ?? 0,
        skillId: (json['skill_id'] ?? '').toString(),
        skillName: (json['skill_name'] ?? '').toString(),
        type: (json['type'] ?? '').toString(),
        title: (json['title'] ?? '').toString(),
        description: (json['description'] ?? '').toString(),
        durationWeeks: (json['duration_weeks'] as num?)?.toInt() ?? 0,
        completed: json['completed'] == true,
      );
}

class Roadmap {
  const Roadmap({
    required this.careerSlug,
    required this.careerTitle,
    required this.steps,
    required this.stepsTotal,
    required this.stepsCompleted,
    required this.totalWeeks,
    required this.overallCoverage,
    this.updatedAt,
  });

  final String careerSlug;
  final String careerTitle;
  final List<RoadmapStep> steps;
  final int stepsTotal;
  final int stepsCompleted;
  final int totalWeeks;
  final double overallCoverage;
  final DateTime? updatedAt;

  double get progress => stepsTotal == 0 ? 0 : stepsCompleted / stepsTotal;

  factory Roadmap.fromJson(Map<String, dynamic> json) {
    DateTime? parse(dynamic v) {
      if (v == null) return null;
      try {
        return DateTime.parse(v.toString());
      } catch (_) {
        return null;
      }
    }

    final steps = (json['steps'] as List? ?? [])
        .whereType<Map>()
        .map((e) => RoadmapStep.fromJson(e.cast<String, dynamic>()))
        .toList();
    return Roadmap(
      careerSlug: (json['career_slug'] ?? '').toString(),
      careerTitle: (json['career_title'] ?? '').toString(),
      steps: steps,
      stepsTotal: (json['steps_total'] as num?)?.toInt() ?? steps.length,
      stepsCompleted: (json['steps_completed'] as num?)?.toInt() ?? 0,
      totalWeeks: (json['total_weeks'] as num?)?.toInt() ?? 0,
      overallCoverage: (json['overall_coverage'] as num?)?.toDouble() ?? 0,
      updatedAt: parse(json['updated_at']),
    );
  }
}

class RoadmapSummary {
  const RoadmapSummary({
    required this.careerSlug,
    required this.careerTitle,
    required this.stepsTotal,
    required this.stepsCompleted,
    required this.totalWeeks,
    required this.overallCoverage,
    this.updatedAt,
  });

  final String careerSlug;
  final String careerTitle;
  final int stepsTotal;
  final int stepsCompleted;
  final int totalWeeks;
  final double overallCoverage;
  final DateTime? updatedAt;

  double get progress => stepsTotal == 0 ? 0 : stepsCompleted / stepsTotal;

  factory RoadmapSummary.fromJson(Map<String, dynamic> json) {
    DateTime? parse(dynamic v) {
      if (v == null) return null;
      try {
        return DateTime.parse(v.toString());
      } catch (_) {
        return null;
      }
    }

    return RoadmapSummary(
      careerSlug: (json['career_slug'] ?? '').toString(),
      careerTitle: (json['career_title'] ?? '').toString(),
      stepsTotal: (json['steps_total'] as num?)?.toInt() ?? 0,
      stepsCompleted: (json['steps_completed'] as num?)?.toInt() ?? 0,
      totalWeeks: (json['total_weeks'] as num?)?.toInt() ?? 0,
      overallCoverage: (json['overall_coverage'] as num?)?.toDouble() ?? 0,
      updatedAt: parse(json['updated_at']),
    );
  }
}
