import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../domain/buyer_trust_models.dart';

class BuyerTrustRepository {
  final ApiClient _client;

  BuyerTrustRepository({required ApiClient client}) : _client = client;

  Future<BuyerTrustStatusModel> getMyTrustStatus() async {
    final response = await _client.dio.get(ApiEndpoints.buyerTrustStatus);
    final raw = response.data;
    final map = (raw is Map<String, dynamic> && raw['data'] is Map)
        ? Map<String, dynamic>.from(raw['data'] as Map)
        : (raw is Map
            ? Map<String, dynamic>.from(raw)
            : <String, dynamic>{});
    return BuyerTrustStatusModel.fromJson(map);
  }
}
