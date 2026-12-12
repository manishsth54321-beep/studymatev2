import '../../core/config/api_config.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/date_formats.dart';
import '../models/study_session.dart';

class StudySessionRepository {
  final ApiClient _client;

  const StudySessionRepository(this._client);

  Future<List<StudySession>> getAll({
    int? subjectId,
    int? assignmentId,
  }) async {
    final query = <String, String>{};
    if (subjectId != null) query['subject_id'] = subjectId.toString();
    if (assignmentId != null) query['assignment_id'] = assignmentId.toString();

    final data = await _client.get(ApiConfig.studySessions, query: query);
    final rows = (data['data'] as List?) ?? const [];
    return rows
        .map((e) => StudySession.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<StudySession> create({
    int? subjectId,
    int? assignmentId,
    String? title,
    required int durationMinutes,
    required DateTime startedAt,
    DateTime? endedAt,
    String? notes,
  }) async {
    final data = await _client.post(
      ApiConfig.studySessions,
      body: {
        'subject_id': subjectId,
        'assignment_id': assignmentId,
        'title': title?.trim(),
        'duration_minutes': durationMinutes,
        'started_at': DateFormats.mysqlDateTime.format(startedAt),
        'ended_at':
            endedAt != null ? DateFormats.mysqlDateTime.format(endedAt) : null,
        'notes': notes?.trim(),
      },
    );
    return StudySession.fromJson(data['data'] as Map<String, dynamic>);
  }

  Future<void> delete(int id) async {
    await _client.delete('${ApiConfig.studySessions}/$id');
  }
}
