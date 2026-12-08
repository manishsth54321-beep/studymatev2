/// Assignment entity synchronized with `/assignments/index.php`.
class Assignment {
  final int id;
  final int userId;
  final int subjectId;
  final String? subjectName;
  final String? subjectColor;
  final String title;
  final String? description;
  final DateTime? dueDate;
  final double estimatedHours;
  final String status; // 'pending', 'in_progress', 'completed'
  final String priority; // 'low', 'medium', 'high'
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const Assignment({
    required this.id,
    required this.userId,
    required this.subjectId,
    this.subjectName,
    this.subjectColor,
    required this.title,
    this.description,
    this.dueDate,
    this.estimatedHours = 1.0,
    this.status = 'pending',
    this.priority = 'medium',
    this.createdAt,
    this.updatedAt,
  });

  bool get isCompleted => status == 'completed';

  Assignment copyWith({
    int? id,
    int? userId,
    int? subjectId,
    String? subjectName,
    String? subjectColor,
    String? title,
    String? description,
    DateTime? dueDate,
    bool clearDueDate = false,
    double? estimatedHours,
    String? status,
    String? priority,
  }) {
    return Assignment(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      subjectId: subjectId ?? this.subjectId,
      subjectName: subjectName ?? this.subjectName,
      subjectColor: subjectColor ?? this.subjectColor,
      title: title ?? this.title,
      description: description ?? this.description,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      estimatedHours: estimatedHours ?? this.estimatedHours,
      status: status ?? this.status,
      priority: priority ?? this.priority,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  factory Assignment.fromJson(Map<String, dynamic> json) {
    return Assignment(
      id: _toInt(json['id']) ?? 0,
      userId: _toInt(json['user_id']) ?? 0,
      subjectId: _toInt(json['subject_id']) ?? 0,
      subjectName: json['subject_name']?.toString(),
      subjectColor: json['subject_color']?.toString(),
      title: (json['title'] ?? '').toString(),
      description: json['description']?.toString(),
      dueDate: _parseDate(json['due_date']),
      estimatedHours: _toDouble(json['estimated_hours']) ?? 1.0,
      status: (json['status'] ?? 'pending').toString(),
      priority: (json['priority'] ?? 'medium').toString(),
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

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    final raw = value.toString().trim();
    if (raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }
}
