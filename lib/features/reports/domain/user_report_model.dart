class UserReportModel {
  final String id;
  final String requestId;
  final String? postId;
  final String? orderId;
  final String reasonCode;
  final String description;
  final List<String> evidenceUrls;
  final String status;
  final String? responsibleParty;
  final String? decisionReason;
  final String? resolutionAction;
  final String? returnShipmentId;
  final DateTime? createdAt;
  final DateTime? resolvedAt;
  final DateTime? returnApprovedAt;
  final DateTime? refundedAt;
  final double? refundAmount;

  const UserReportModel({
    required this.id,
    required this.requestId,
    this.postId,
    this.orderId,
    required this.reasonCode,
    required this.description,
    required this.evidenceUrls,
    required this.status,
    this.responsibleParty,
    this.decisionReason,
    this.resolutionAction,
    this.returnShipmentId,
    this.createdAt,
    this.resolvedAt,
    this.returnApprovedAt,
    this.refundedAt,
    this.refundAmount,
  });

  factory UserReportModel.fromJson(Map<String, dynamic> json) {
    DateTime? date(String key) =>
        DateTime.tryParse(json[key]?.toString() ?? '');
    return UserReportModel(
      id: json['id']?.toString() ?? '',
      requestId: json['requestId']?.toString() ?? '',
      postId: json['postId']?.toString(),
      orderId: json['orderId']?.toString(),
      reasonCode: json['reasonCode']?.toString() ?? 'OTHER',
      description: json['description']?.toString() ?? '',
      evidenceUrls: (json['evidenceUrls'] as List<dynamic>? ?? const [])
          .map((value) => value.toString())
          .toList(growable: false),
      status: json['status']?.toString() ?? 'OPEN',
      responsibleParty: json['responsibleParty']?.toString(),
      decisionReason: json['decisionReason']?.toString(),
      resolutionAction: json['resolutionAction']?.toString(),
      returnShipmentId: json['returnShipmentId']?.toString(),
      createdAt: date('createdAt'),
      resolvedAt: date('resolvedAt'),
      returnApprovedAt: date('returnApprovedAt'),
      refundedAt: date('refundedAt'),
      refundAmount: (json['refundAmount'] as num?)?.toDouble(),
    );
  }
}
