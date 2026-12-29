/// Report metadata (the PDF bytes are fetched separately via /download).
class ReportMetadata {
  const ReportMetadata({
    required this.id,
    required this.sizeBytes,
    required this.assessmentsCompleted,
    required this.interviewsCount,
    required this.roadmapsCount,
    this.createdAt,
    this.topOverall,
    this.topTitle,
  });

  final String id;
  final int sizeBytes;
  final int assessmentsCompleted;
  final int interviewsCount;
  final int roadmapsCount;
  final double? topOverall;
  final String? topTitle;
  final DateTime? createdAt;

  String get sizePretty {
    if (sizeBytes < 1024) return '$sizeBytes B';
    final kb = sizeBytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    return '${(kb / 1024).toStringAsFixed(1)} MB';
  }

  factory ReportMetadata.fromJson(Map<String, dynamic> json) {
    DateTime? parse(dynamic v) {
      if (v == null) return null;
      try {
        return DateTime.parse(v.toString());
      } catch (_) {
        return null;
      }
    }

    return ReportMetadata(
      id: (json['id'] ?? '').toString(),
      sizeBytes: (json['size_bytes'] as num?)?.toInt() ?? 0,
      assessmentsCompleted: (json['assessments_completed'] as num?)?.toInt() ?? 0,
      interviewsCount: (json['interviews_count'] as num?)?.toInt() ?? 0,
      roadmapsCount: (json['roadmaps_count'] as num?)?.toInt() ?? 0,
      topOverall: (json['top_overall'] as num?)?.toDouble(),
      topTitle: json['top_title']?.toString(),
      createdAt: parse(json['created_at']),
    );
  }
}
