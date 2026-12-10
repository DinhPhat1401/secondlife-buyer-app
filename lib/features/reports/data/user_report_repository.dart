import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../domain/user_report_model.dart';

class UserReportRepository {
  final ApiClient _client;
  UserReportRepository(this._client);

  Future<List<UserReportModel>> getMine({int page = 0, int size = 50}) async {
    final response = await _client.get<Map<String, dynamic>>(
      ApiEndpoints.userReportsMine,
      queryParameters: {'page': page, 'size': size},
    );
    final raw = response.data;
    final data =
        raw is Map<String, dynamic> && raw['data'] is Map<String, dynamic>
        ? raw['data'] as Map<String, dynamic>
        : raw;
    final rawItems = data is Map<String, dynamic>
        ? (data['items'] ?? data['content'])
        : data;
    final items = rawItems is List ? rawItems : const <dynamic>[];
    return items
        .whereType<Map<String, dynamic>>()
        .map(UserReportModel.fromJson)
        .toList(growable: false);
  }

  Future<String> uploadEvidence(String path) async {
    final extension = path.split('.').last.toLowerCase();
    final subtype = extension == 'jpg' ? 'jpeg' : extension;
    if (!const {'jpeg', 'png', 'webp'}.contains(subtype)) {
      throw const FormatException('Bằng chứng chỉ hỗ trợ JPEG, PNG hoặc WEBP.');
    }
    final file = await MultipartFile.fromFile(
      path,
      contentType: DioMediaType('image', subtype),
    );
    final response = await _client.post<Map<String, dynamic>>(
      ApiEndpoints.reportEvidence,
      data: FormData.fromMap({'file': file}),
    );
    final data = response.data;
    final payload =
        data is Map<String, dynamic> && data['data'] is Map<String, dynamic>
        ? data['data'] as Map<String, dynamic>
        : data;
    final evidenceUrl = payload?['evidenceUrl']?.toString();
    if (evidenceUrl == null || evidenceUrl.isEmpty) {
      throw const FormatException(
        'Backend không trả evidenceUrl cho tệp đã tải lên.',
      );
    }
    return evidenceUrl;
  }

  Future<UserReportModel> createOrderReport({
    required String orderId,
    required String reasonCode,
    required String description,
    required List<String> evidenceUrls,
  }) async {
    final response = await _client.post<Map<String, dynamic>>(
      ApiEndpoints.userReports,
      data: {
        'requestId': const Uuid().v4(),
        'orderId': orderId,
        'postId': null,
        'reasonCode': reasonCode,
        'description': description.trim(),
        'evidenceUrls': evidenceUrls,
      },
    );
    return _readReport(response.data);
  }

  Future<UserReportModel> createListingReport({
    required String postId,
    required String reasonCode,
    required String description,
    required List<String> evidenceUrls,
  }) async {
    final response = await _client.post<Map<String, dynamic>>(
      ApiEndpoints.reportListing(postId),
      data: {
        'requestId': const Uuid().v4(),
        'reasonCode': reasonCode,
        'description': description.trim(),
        'evidenceUrls': evidenceUrls,
      },
    );
    return _readReport(response.data);
  }

  /// POST /api/v1/reports/{reportId}/responses
  Future<void> submitSupplementalEvidence({
    required String reportId,
    required String message,
    required List<String> evidenceUrls,
  }) async {
    await _client.post<Map<String, dynamic>>(
      ApiEndpoints.reportSubmissions(reportId),
      data: {
        'requestId': const Uuid().v4(),
        'description': message.trim(),
        'evidenceUrls': evidenceUrls,
      },
    );
  }

  UserReportModel _readReport(Map<String, dynamic>? data) {
    final payload = data != null && data['data'] is Map<String, dynamic>
        ? data['data'] as Map<String, dynamic>
        : data;
    if (payload == null)
      throw const FormatException('Phản hồi khiếu nại rỗng.');
    return UserReportModel.fromJson(payload);
  }
}
