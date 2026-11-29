import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/error_handler.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/policy_models.dart';

class _CachedPolicyEntry {
  final PolicyVersionModel policy;
  final DateTime cachedAt;

  const _CachedPolicyEntry(this.policy, this.cachedAt);
}

class PolicyRepository {
  final ApiClient client;
  final Map<String, _CachedPolicyEntry> _currentCache = {};

  PolicyRepository({required this.client});

  String _cacheKey(String type, String? audience, String language) =>
      '$type|${audience ?? ''}|$language';

  Future<PolicyVersionModel> getCurrentPolicy({
    String type = 'TERMS_OF_SERVICE',
    String? audience,
    String language = 'vi',
    bool forceRefresh = false,
  }) async {
    final key = _cacheKey(type, audience, language);
    final cached = _currentCache[key];
    if (!forceRefresh &&
        cached != null &&
        DateTime.now().difference(cached.cachedAt) <
            const Duration(minutes: 1)) {
      return cached.policy;
    }

    final queryParameters = <String, dynamic>{
      'type': type,
      'language': language,
      if (audience != null && audience.trim().isNotEmpty)
        'audience': audience.trim(),
    };

    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.policyCurrent,
      queryParameters: queryParameters,
    );
    final data = response.data;
    if (data == null) {
      throw Exception('Không thể tải nội dung Điều khoản sử dụng hiện hành.');
    }
    final model = PolicyVersionModel.fromJson(data);
    _currentCache[key] = _CachedPolicyEntry(model, DateTime.now());
    return model;
  }

  Future<PolicyVersionModel> getPolicyVersion(String versionId) async {
    final response = await client.get<Map<String, dynamic>>(
      '${ApiEndpoints.policyVersions}/$versionId',
    );
    final data = response.data;
    if (data == null) {
      throw Exception('Không thể tải chi tiết phiên bản điều khoản.');
    }
    return PolicyVersionModel.fromJson(data);
  }

  Future<List<PolicyVersionModel>> listPublishedVersions({
    String type = 'TERMS_OF_SERVICE',
    String? audience,
    String language = 'vi',
  }) async {
    final queryParameters = <String, dynamic>{
      'type': type,
      'language': language,
      if (audience != null && audience.trim().isNotEmpty)
        'audience': audience.trim(),
    };
    final response = await client.get<dynamic>(
      ApiEndpoints.policyVersions,
      queryParameters: queryParameters,
    );
    final raw = response.data;
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map(
            (e) => PolicyVersionModel.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    }
    return const [];
  }

  Future<List<PolicyVersionModel>> getApplicablePolicies() async {
    final response = await client.get<dynamic>(ApiEndpoints.policyApplicable);
    final raw = response.data;
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map(
            (e) => PolicyVersionModel.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    }
    if (raw is Map) {
      final listRaw = raw['policies'] ?? raw['items'] ?? raw['applicablePolicies'];
      if (listRaw is List) {
        return listRaw
            .whereType<Map>()
            .map(
              (e) => PolicyVersionModel.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
      }
    }
    return const [];
  }

  void clearCache() {
    _currentCache.clear();
  }

  Future<PolicyAcceptanceStatusModel> getAcceptanceStatus({
    String type = 'TERMS_OF_SERVICE',
    String? audience,
    String language = 'vi',
  }) async {
    final queryParameters = <String, dynamic>{
      'type': type,
      'language': language,
      if (audience != null && audience.trim().isNotEmpty)
        'audience': audience.trim(),
    };
    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.policyAcceptanceStatus,
      queryParameters: queryParameters,
    );
    final data = response.data;
    if (data == null) {
      throw Exception('Không thể kiểm tra trạng thái chấp thuận chính sách.');
    }
    return PolicyAcceptanceStatusModel.fromJson(data);
  }

  Future<PendingPoliciesModel> getPendingPolicies() async {
    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.policyAcceptancePending,
    );
    final data = response.data;
    if (data == null) {
      throw Exception('Không thể kiểm tra danh sách điều khoản bắt buộc.');
    }
    return PendingPoliciesModel.fromJson(data);
  }

  Future<PolicyAcceptanceStatusModel> acceptPolicy({
    required String policyVersionId,
    String source = 'MOBILE_BUYER',
    String context = 'POLICY_UPDATE',
    String locale = 'vi',
  }) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.policyAcceptance,
      data: {
        'policyVersionId': policyVersionId,
        'accepted': true,
        'source': source,
        'context': context,
        'locale': locale,
      },
    );
    final data = response.data;
    if (data == null) {
      throw Exception('Không thể ghi nhận xác nhận chính sách.');
    }
    clearCache();
    return PolicyAcceptanceStatusModel.fromJson(data);
  }
}

class PolicyConsentState {
  final bool isChecking;
  final bool isSubmitting;
  final List<PolicyAcceptanceStatusModel> pendingPolicies;
  final String? errorMessage;
  final bool offlineBlocked;
  final List<PolicyAcceptanceStatusModel> allApplicablePolicies;
  final bool versionConflict;

  const PolicyConsentState({
    this.isChecking = false,
    this.isSubmitting = false,
    this.pendingPolicies = const [],
    this.errorMessage,
    this.offlineBlocked = false,
    this.allApplicablePolicies = const [],
    this.versionConflict = false,
  });

  bool get requiresBlockingModal =>
      pendingPolicies.isNotEmpty || offlineBlocked;

  PolicyConsentState copyWith({
    bool? isChecking,
    bool? isSubmitting,
    List<PolicyAcceptanceStatusModel>? pendingPolicies,
    String? errorMessage,
    bool clearError = false,
    bool? offlineBlocked,
    List<PolicyAcceptanceStatusModel>? allApplicablePolicies,
    bool? versionConflict,
  }) {
    return PolicyConsentState(
      isChecking: isChecking ?? this.isChecking,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      pendingPolicies: pendingPolicies ?? this.pendingPolicies,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      offlineBlocked: offlineBlocked ?? this.offlineBlocked,
      allApplicablePolicies:
          allApplicablePolicies ?? this.allApplicablePolicies,
      versionConflict: versionConflict ?? this.versionConflict,
    );
  }
}

class PolicyConsentNotifier extends Notifier<PolicyConsentState> {
  @override
  PolicyConsentState build() {
    return const PolicyConsentState();
  }

  PolicyRepository get _repository => ref.read(policyRepositoryProvider);

  Future<PendingPoliciesModel> _fetchPendingWithFallback() async {
    try {
      return await _repository.getPendingPolicies();
    } on AppException catch (e) {
      if (e.statusCode == 404 || e.statusCode == 405) {
        final status = await _repository.getAcceptanceStatus();
        final needsAccept =
            status.requiresAcceptance && !status.acceptedCurrentVersion;
        return PendingPoliciesModel(
          hasPendingMandatory: needsAccept,
          pendingCount: needsAccept ? 1 : 0,
          pendingPolicies: needsAccept ? [status] : const [],
          allApplicablePolicies: [status],
        );
      }
      rethrow;
    }
  }

  Future<void> checkPendingConsent({bool force = false}) async {
    if (state.isChecking && !force) return;
    state = state.copyWith(
      isChecking: true,
      clearError: true,
      versionConflict: false,
    );

    try {
      final result = await _fetchPendingWithFallback();
      if (!ref.mounted) return;
      state = state.copyWith(
        isChecking: false,
        pendingPolicies: result.pendingPolicies,
        allApplicablePolicies: result.allApplicablePolicies,
        offlineBlocked: false,
        clearError: true,
        versionConflict: false,
      );
    } on AppException catch (e) {
      if (!ref.mounted) return;
      if (e.statusCode == 401) {
        state = state.copyWith(
          isChecking: false,
          offlineBlocked: false,
          clearError: true,
        );
        return;
      }
      state = state.copyWith(
        isChecking: false,
        offlineBlocked: true,
        errorMessage: e.message,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isChecking: false,
        offlineBlocked: true,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<bool> acceptPendingPolicy(String policyVersionId) async {
    if (state.isSubmitting) return false;
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      versionConflict: false,
    );

    try {
      await _repository.acceptPolicy(
        policyVersionId: policyVersionId,
        source: 'MOBILE_BUYER',
        context: 'POLICY_UPDATE',
        locale: 'vi',
      );
      _repository.clearCache();

      final refreshed = await _fetchPendingWithFallback();
      if (!ref.mounted) return true;
      state = state.copyWith(
        isSubmitting: false,
        pendingPolicies: refreshed.pendingPolicies,
        allApplicablePolicies: refreshed.allApplicablePolicies,
        offlineBlocked: false,
        clearError: true,
        versionConflict: false,
      );
      return true;
    } on AppException catch (e) {
      if (!ref.mounted) return false;
      if (e.statusCode == 409) {
        _repository.clearCache();
        try {
          final refreshed = await _fetchPendingWithFallback();
          if (!ref.mounted) return false;
          state = state.copyWith(
            isSubmitting: false,
            pendingPolicies: refreshed.pendingPolicies,
            allApplicablePolicies: refreshed.allApplicablePolicies,
            offlineBlocked: false,
            versionConflict: true,
            errorMessage:
                'Điều khoản đã có phiên bản mới hơn. Vui lòng đọc và xác nhận lại phiên bản mới nhất.',
          );
        } catch (_) {
          if (!ref.mounted) return false;
          state = state.copyWith(
            isSubmitting: false,
            versionConflict: true,
            errorMessage:
                'Điều khoản đã có phiên bản mới hơn. Vui lòng thử lại để tải phiên bản mới nhất.',
          );
        }
        return false;
      }
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: e.message,
      );
      return false;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  void reset() {
    _repository.clearCache();
    state = const PolicyConsentState();
  }
}

final policyRepositoryProvider = Provider<PolicyRepository>((ref) {
  return PolicyRepository(client: ref.watch(apiClientProvider));
});

final currentTermsPolicyProvider = FutureProvider<PolicyVersionModel>((ref) {
  return ref.watch(policyRepositoryProvider).getCurrentPolicy();
});

final policyConsentNotifierProvider =
    NotifierProvider<PolicyConsentNotifier, PolicyConsentState>(
      PolicyConsentNotifier.new,
    );
