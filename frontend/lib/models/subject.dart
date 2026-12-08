/// Academic subject entity synchronized with `/subjects/index.php`.
class SubjectModel {
  final int id;
  final int userId;
  final String name;
  final String? code;
  final String color;
  final String? description;
  final int assignmentCount;
  final int totalStudyMinutes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const SubjectModel({
    required this.id,
    required this.userId,
    required this.name,
    this.code,
    this.color = '#4F46E5',
    this.description,
    this.assignmentCount = 0,
    this.totalStudyMinutes = 0,
    this.createdAt,
    this.updatedAt,
  });

  factory SubjectModel.fromJson(Map<String, dynamic> json) {
    return SubjectModel(
      id: _toInt(json['id']) ?? 0,
      userId: _toInt(json['user_id']) ?? 0,
      name: (json['name'] ?? '').toString(),
      code: json['code']?.toString(),
      color: (json['color'] ?? '#4F46E5').toString(),
      description: json['description']?.toString(),
      assignmentCount: _toInt(json['assignment_count']) ?? 0,
      totalStudyMinutes: _toInt(json['total_study_minutes']) ?? 0,
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
    );
  }

  Map<String, dynamic> toPayload() {
    return {
      'name': name,
      'code': code,
      'color': color,
      'description': description,
    };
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
