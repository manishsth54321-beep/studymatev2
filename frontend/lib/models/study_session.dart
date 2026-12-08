/// Study session entity synchronized with `/study_sessions/index.php`.
class StudySession {
  final int id;
  final int userId;
  final int? subjectId;
  final String? subjectName;
  final String? subjectColor;
  final int? assignmentId;
  final String? assignmentTitle;
  final String? title;
  final int durationMinutes;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String? notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const StudySession({
    required this.id,
    required this.userId,
    this.subjectId,
    this.subjectName,
    this.subjectColor,
    this.assignmentId,
    this.assignmentTitle,
    this.title,
    required this.durationMinutes,
    required this.startedAt,
    this.endedAt,
    this.notes,
    this.createdAt,
    this.updatedAt,
  });

  factory StudySession.fromJson(Map<String, dynamic> json) {
    return StudySession(
      id: _toInt(json['id']) ?? 0,
      userId: _toInt(json['user_id']) ?? 0,
      subjectId: _toInt(json['subject_id']),
      subjectName: json['subject_name']?.toString(),
      subjectColor: json['subject_color']?.toString(),
      assignmentId: _toInt(json['assignment_id']),
      assignmentTitle: json['assignment_title']?.toString(),
      title: json['title']?.toString(),
      durationMinutes: _toInt(json['duration_minutes']) ?? 0,
      startedAt: _parseDate(json['started_at']) ?? DateTime.now(),
      endedAt: _parseDate(json['ended_at']),
      notes: json['notes']?.toString(),
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
    );
  }

  static int? _toInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    final raw = value.toString().trim();
    if (raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }
}
