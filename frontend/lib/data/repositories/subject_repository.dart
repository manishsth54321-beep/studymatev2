import '../../core/config/api_config.dart';
import '../../core/network/api_client.dart';
import '../models/subject.dart';

class SubjectRepository {
  final ApiClient _client;

  const SubjectRepository(this._client);

  Future<List<SubjectModel>> getAll() async {
    final data = await _client.get(ApiConfig.subjects);
    final rows = (data['data'] as List?) ?? const [];
    return rows
        .map((e) => SubjectModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<SubjectModel> create({
    required String name,
    String? code,
    String color = '#4F46E5',
    String? description,
  }) async {
    final data = await _client.post(
      ApiConfig.subjects,
      body: {
        'name': name.trim(),
        'code': code?.trim(),
        'color': color,
        'description': description?.trim(),
      },
    );
    return SubjectModel.fromJson(data['data'] as Map<String, dynamic>);
  }

  Future<SubjectModel> update({
    required int id,
    required String name,
    String? code,
    String color = '#4F46E5',
    String? description,
  }) async {
    final data = await _client.put(
      '${ApiConfig.subjects}/$id',
      body: {
        'name': name.trim(),
        'code': code?.trim(),
        'color': color,
        'description': description?.trim(),
      },
    );
    return SubjectModel.fromJson(data['data'] as Map<String, dynamic>);
  }

  Future<void> delete(int id) async {
    await _client.delete('${ApiConfig.subjects}/$id');
  }
}
