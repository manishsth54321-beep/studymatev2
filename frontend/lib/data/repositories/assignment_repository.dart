import '../../core/config/api_config.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/date_formats.dart';
import '../models/assignment.dart';

class AssignmentRepository {
  final ApiClient _client;

  const AssignmentRepository(this._client);

  Future<List<Assignment>> getAll({
    int? subjectId,
    String? status,
    String? priority,
  }) async {
    final query = <String, String>{};
    if (subjectId != null) query['subject_id'] = subjectId.toString();
    if (status != null && status.isNotEmpty) query['status'] = status;
    if (priority != null && priority.isNotEmpty) query['priority'] = priority;

    final data = await _client.get(ApiConfig.assignments, query: query);
    final rows = (data['data'] as List?) ?? const [];
    return rows
        .map((e) => Assignment.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Assignment> create({
    required int subjectId,
    required String title,
    String? description,
    DateTime? dueDate,
    double estimatedHours = 1.0,
    String status = 'pending',
    String priority = 'medium',
  }) async {
    final data = await _client.post(
      ApiConfig.assignments,
      body: {
        'subject_id': subjectId,
        'title': title.trim(),
        'description': description?.trim(),
        'due_date':
            dueDate != null ? DateFormats.mysqlDateTime.format(dueDate) : null,
        'estimated_hours': estimatedHours,
        'status': status,
        'priority': priority,
      },
    );
    return Assignment.fromJson(data['data'] as Map<String, dynamic>);
  }

  Future<Assignment> update({
    required int id,
    int? subjectId,
    String? title,
    String? description,
    DateTime? dueDate,
    bool updateDueDate = false,
    double? estimatedHours,
    String? status,
    String? priority,
  }) async {
    final payload = <String, dynamic>{};
    if (subjectId != null) payload['subject_id'] = subjectId;
    if (title != null) payload['title'] = title.trim();
    if (description != null) payload['description'] = description.trim();
    if (updateDueDate) {
      payload['due_date'] =
          dueDate != null ? DateFormats.mysqlDateTime.format(dueDate) : null;
    }
    if (estimatedHours != null) payload['estimated_hours'] = estimatedHours;
    if (status != null) payload['status'] = status;
    if (priority != null) payload['priority'] = priority;

    final data = await _client.put(
      '${ApiConfig.assignments}/$id',
      body: payload,
    );
    return Assignment.fromJson(data['data'] as Map<String, dynamic>);
  }

  Future<void> delete(int id) async {
    await _client.delete('${ApiConfig.assignments}/$id');
  }
}
