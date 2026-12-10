class PolicyLabels {
  static String policyTypeLabel(String type) {
    switch (type.toUpperCase()) {
      case 'TERMS_OF_SERVICE':
        return 'Điều khoản sử dụng chung';
      case 'BUYER_TERMS':
        return 'Điều khoản Người mua';
      case 'SELLER_TERMS':
        return 'Điều khoản Người bán';
      case 'INSPECTOR_TERMS':
        return 'Điều khoản Kiểm định viên';
      case 'PRIVACY_POLICY':
        return 'Chính sách bảo mật';
      default:
        return RegExp(r'^[A-Z0-9_]+$').hasMatch(type.trim())
            ? 'Chính sách hệ thống'
            : type;
    }
  }

  static String audienceLabel(String audience) {
    switch (audience.toUpperCase()) {
      case 'ALL_USERS':
        return 'Tất cả người dùng';
      case 'BUYER':
        return 'Người mua';
      case 'SELLER':
        return 'Người bán';
      case 'INSPECTOR':
        return 'Kiểm định viên';
      case 'INSPECTION_CENTER':
        return 'Trung tâm kiểm định';
      case 'STAFF':
        return 'Nhân viên vận hành';
      default:
        return RegExp(r'^[A-Z0-9_]+$').hasMatch(audience.trim())
            ? 'Người dùng hệ thống'
            : audience;
    }
  }

  static String statusLabel(String status) {
    switch (status.toUpperCase()) {
      case 'ACTIVE':
        return 'Đang hiệu lực';
      case 'SUPERSEDED':
        return 'Phiên bản cũ';
      case 'ARCHIVED':
        return 'Đã lưu trữ';
      case 'SCHEDULED':
        return 'Chờ hiệu lực';
      case 'DRAFT':
        return 'Bản nháp';
      default:
        return RegExp(r'^[A-Z0-9_]+$').hasMatch(status.trim())
            ? 'Đang cập nhật'
            : status;
    }
  }
}

class PolicyVersionModel {
  final String id;
  final String policyType;
  final String audience;
  final String language;
  final String title;
  final String version;
  final String contentMarkdown;
  final String contentHash;
  final String status;
  final bool mandatoryAcceptance;
  final bool requiresReacceptance;
  final String? changeSummary;
  final DateTime? createdAt;
  final DateTime? scheduledAt;
  final DateTime? publishedAt;
  final DateTime? effectiveAt;
  final DateTime? updatedAt;
  final DateTime? archivedAt;

  const PolicyVersionModel({
    required this.id,
    required this.policyType,
    this.audience = 'ALL_USERS',
    this.language = 'vi',
    required this.title,
    required this.version,
    required this.contentMarkdown,
    required this.contentHash,
    required this.status,
    this.mandatoryAcceptance = true,
    required this.requiresReacceptance,
    this.changeSummary,
    this.createdAt,
    this.scheduledAt,
    this.publishedAt,
    this.effectiveAt,
    this.updatedAt,
    this.archivedAt,
  });

  factory PolicyVersionModel.fromJson(Map<String, dynamic> json) {
    return PolicyVersionModel(
      id: (json['id'] ?? '').toString(),
      policyType: (json['policyType'] ?? 'TERMS_OF_SERVICE').toString(),
      audience: (json['audience'] ?? 'ALL_USERS').toString(),
      language: (json['language'] ?? 'vi').toString(),
      title: (json['title'] ?? 'Điều khoản sử dụng và Quy chế hoạt động SecondLife')
          .toString(),
      version: (json['version'] ?? '1.0.0').toString(),
      contentMarkdown: (json['contentMarkdown'] ?? '').toString(),
      contentHash: (json['contentHash'] ?? '').toString(),
      status: (json['status'] ?? 'ACTIVE').toString(),
      mandatoryAcceptance: json['mandatoryAcceptance'] != false,
      requiresReacceptance: json['requiresReacceptance'] != false,
      changeSummary: parseOptionalString(json['changeSummary']),
      createdAt: parseDate(json['createdAt']),
      scheduledAt: parseDate(json['scheduledAt']),
      publishedAt: parseDate(json['publishedAt']),
      effectiveAt: parseDate(json['effectiveAt']),
      updatedAt: parseDate(json['updatedAt']),
      archivedAt: parseDate(json['archivedAt']),
    );
  }

  static DateTime? parseDate(dynamic raw) {
    if (raw == null) return null;
    final text = raw.toString().trim();
    if (text.isEmpty) return null;
    return DateTime.tryParse(text)?.toLocal();
  }

  static String? parseOptionalString(dynamic raw) {
    if (raw == null) return null;
    final text = raw.toString().trim();
    return text.isEmpty ? null : text;
  }
}

class PolicyAcceptanceStatusModel {
  final String policyType;
  final String audience;
  final String language;
  final String activePolicyVersionId;
  final String activeVersion;
  final String activeTitle;
  final String? changeSummary;
  final DateTime? publishedAt;
  final DateTime? effectiveAt;
  final bool mandatoryAcceptance;
  final bool requiresReacceptance;
  final bool requiresAcceptance;
  final bool acceptedCurrentVersion;
  final DateTime? acceptedAt;
  final DateTime? lastConfirmedAt;
  final String? lastAcceptedVersion;
  final DateTime? lastAcceptedAt;

  const PolicyAcceptanceStatusModel({
    required this.policyType,
    this.audience = 'ALL_USERS',
    this.language = 'vi',
    required this.activePolicyVersionId,
    required this.activeVersion,
    required this.activeTitle,
    this.changeSummary,
    this.publishedAt,
    this.effectiveAt,
    this.mandatoryAcceptance = true,
    this.requiresReacceptance = true,
    required this.requiresAcceptance,
    required this.acceptedCurrentVersion,
    this.acceptedAt,
    this.lastConfirmedAt,
    this.lastAcceptedVersion,
    this.lastAcceptedAt,
  });

  factory PolicyAcceptanceStatusModel.fromJson(Map<String, dynamic> json) {
    return PolicyAcceptanceStatusModel(
      policyType: (json['policyType'] ?? 'TERMS_OF_SERVICE').toString(),
      audience: (json['audience'] ?? 'ALL_USERS').toString(),
      language: (json['language'] ?? 'vi').toString(),
      activePolicyVersionId: (json['activePolicyVersionId'] ?? '').toString(),
      activeVersion: (json['activeVersion'] ?? '').toString(),
      activeTitle: (json['activeTitle'] ?? '').toString(),
      changeSummary: PolicyVersionModel.parseOptionalString(
        json['changeSummary'],
      ),
      publishedAt: PolicyVersionModel.parseDate(json['publishedAt']),
      effectiveAt: PolicyVersionModel.parseDate(json['effectiveAt']),
      mandatoryAcceptance: json['mandatoryAcceptance'] != false,
      requiresReacceptance: json['requiresReacceptance'] != false,
      requiresAcceptance: json['requiresAcceptance'] == true,
      acceptedCurrentVersion: json['acceptedCurrentVersion'] == true,
      acceptedAt: PolicyVersionModel.parseDate(json['acceptedAt']),
      lastConfirmedAt: PolicyVersionModel.parseDate(json['lastConfirmedAt']),
      lastAcceptedVersion: PolicyVersionModel.parseOptionalString(
        json['lastAcceptedVersion'],
      ),
      lastAcceptedAt: PolicyVersionModel.parseDate(json['lastAcceptedAt']),
    );
  }
}

class PendingPoliciesModel {
  final bool hasPendingMandatory;
  final int pendingCount;
  final List<PolicyAcceptanceStatusModel> pendingPolicies;
  final List<PolicyAcceptanceStatusModel> allApplicablePolicies;

  const PendingPoliciesModel({
    required this.hasPendingMandatory,
    required this.pendingCount,
    required this.pendingPolicies,
    required this.allApplicablePolicies,
  });

  factory PendingPoliciesModel.fromJson(Map<String, dynamic> json) {
    final pendingRaw = json['pendingPolicies'];
    final allRaw = json['allApplicablePolicies'];

    final pendingList = pendingRaw is List
        ? pendingRaw
              .whereType<Map>()
              .map(
                (item) => PolicyAcceptanceStatusModel.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
        : const <PolicyAcceptanceStatusModel>[];

    final allList = allRaw is List
        ? allRaw
              .whereType<Map>()
              .map(
                (item) => PolicyAcceptanceStatusModel.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
        : const <PolicyAcceptanceStatusModel>[];

    final countRaw = json['pendingCount'];
    final parsedCount = countRaw is num ? countRaw.toInt() : pendingList.length;
    final hasPending = json['hasPendingMandatory'] is bool
        ? json['hasPendingMandatory'] as bool
        : pendingList.isNotEmpty;

    return PendingPoliciesModel(
      hasPendingMandatory: hasPending,
      pendingCount: parsedCount,
      pendingPolicies: pendingList,
      allApplicablePolicies: allList,
    );
  }
}
