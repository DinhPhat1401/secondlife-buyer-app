import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:secondlife_app_buyer/core/network/api_client.dart';
import 'package:secondlife_app_buyer/core/network/api_endpoints.dart';
import 'package:secondlife_app_buyer/core/network/error_handler.dart';
import '../domain/wallet_models.dart';

class WalletRepository {
  final ApiClient client;

  WalletRepository({required this.client});

  Future<SellerWalletModel> getMyWallet() async {
    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.walletMe,
    );
    final data = response.data;
    if (data == null) {
      throw AppException(message: 'Không nhận được dữ liệu ví từ máy chủ');
    }
    final payload = data['data'] ?? data;
    return SellerWalletModel.fromJson(payload as Map<String, dynamic>);
  }

  Future<List<WalletTransactionModel>> getTransactions({
    int page = 0,
    int size = 20,
    String? type,
  }) async {
    final queryParams = <String, dynamic>{
      'page': page,
      'size': size,
      'sort': 'createdAt,desc',
    };
    if (type != null && type.trim().isNotEmpty && type.toUpperCase() != 'ALL') {
      queryParams['type'] = type.trim().toUpperCase();
    }
    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.walletTransactions,
      queryParameters: queryParams,
    );
    final data = response.data;
    List<dynamic> list = [];
    if (data != null) {
      if (data['content'] is List) {
        list = data['content'] as List;
      } else if (data['data'] is List) {
        list = data['data'] as List;
      } else if (data['items'] is List) {
        list = data['items'] as List;
      }
    }
    final items = list
        .map(
          (item) =>
              WalletTransactionModel.fromJson(item as Map<String, dynamic>),
        )
        .toList();
    items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items;
  }

  Future<List<WalletWithdrawalModel>> getWithdrawals({
    int page = 0,
    int size = 20,
  }) async {
    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.walletWithdrawals,
      queryParameters: {'page': page, 'size': size, 'sort': 'createdAt,desc'},
    );
    final data = response.data;
    List<dynamic> list = [];
    if (data != null) {
      if (data['content'] is List) {
        list = data['content'] as List;
      } else if (data['data'] is List) {
        list = data['data'] as List;
      } else if (data['items'] is List) {
        list = data['items'] as List;
      }
    }
    final items = list
        .map(
          (item) =>
              WalletWithdrawalModel.fromJson(item as Map<String, dynamic>),
        )
        .toList();
    items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items;
  }

  Future<List<WithdrawalStatusHistoryModel>> getWithdrawalHistory(
    String withdrawalId,
  ) async {
    try {
      final response = await client.get<dynamic>(
        ApiEndpoints.walletWithdrawalHistory(withdrawalId),
      );
      final raw = response.data;
      final list = raw is List
          ? raw
          : (raw is Map && raw['data'] is List ? raw['data'] as List : const []);
      return list
          .whereType<Map>()
          .map(
            (e) => WithdrawalStatusHistoryModel.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<Uint8List?> getWithdrawalEvidenceBytes(String evidenceUrl) async {
    try {
      final response = await client.dio.get<List<int>>(
        evidenceUrl,
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) return null;
      return Uint8List.fromList(bytes);
    } catch (_) {
      return null;
    }
  }

  Future<List<SavedBankAccountModel>> getSavedBankAccounts() async {
    final response = await client.get<dynamic>(ApiEndpoints.meBankAccounts);
    final raw = response.data;
    final list = raw is List
        ? raw
        : (raw is Map && raw['data'] is List ? raw['data'] as List : const []);
    return list
        .whereType<Map>()
        .map(
          (e) => SavedBankAccountModel.fromJson(Map<String, dynamic>.from(e)),
        )
        .toList();
  }

  Future<List<BankAccountHistoryModel>> getBankAccountHistory() async {
    try {
      final response = await client.get<dynamic>(
        ApiEndpoints.meBankAccountHistory,
      );
      final raw = response.data;
      final list = raw is List
          ? raw
          : (raw is Map && raw['data'] is List ? raw['data'] as List : const []);
      return list
          .whereType<Map>()
          .map(
            (e) =>
                BankAccountHistoryModel.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<String> saveBankAccount({
    required String bankCode,
    required String bankName,
    required String accountNumber,
    required String accountHolderName,
  }) async {
    final response = await client.post<dynamic>(
      ApiEndpoints.meBankAccounts,
      data: {
        'bankCode': bankCode.trim(),
        'bankName': bankName.trim(),
        'accountNumber': accountNumber.replaceAll(RegExp(r'\s+'), ''),
        'accountHolderName': accountHolderName.trim().toUpperCase(),
      },
    );
    final raw = response.data;
    if (raw is Map && raw['data'] != null) {
      return raw['data'].toString();
    }
    return raw?.toString().replaceAll('"', '') ?? '';
  }

  Future<void> updateBankAccount({
    required String id,
    required String bankCode,
    required String bankName,
    required String accountNumber,
    required String accountHolderName,
  }) async {
    await client.put<dynamic>(
      ApiEndpoints.meBankAccountById(id),
      data: {
        'bankCode': bankCode.trim(),
        'bankName': bankName.trim(),
        'accountNumber': accountNumber.replaceAll(RegExp(r'\s+'), ''),
        'accountHolderName': accountHolderName.trim().toUpperCase(),
      },
    );
  }

  Future<void> deleteBankAccount(String id) async {
    await client.delete<dynamic>(ApiEndpoints.meBankAccountById(id));
  }

  Future<WalletWithdrawalModel> requestWithdrawal({
    required double amount,
    required String bankCode,
    required String accountNumber,
    required String accountHolderName,
    required String bankName,
    required String idempotencyKey,
    required String warningVersion,
  }) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.walletWithdrawals,
      data: {
        'amount': amount.toInt(),
        'bankCode': bankCode,
        'accountNumber': accountNumber.trim(),
        'accountHolderName': accountHolderName.toUpperCase().trim(),
        'bankName': bankName.trim(),
      },
      options: Options(
        headers: {
          'Idempotency-Key': idempotencyKey,
          'X-Bank-Info-Confirmed': 'true',
          'X-Bank-Info-Warning-Version': warningVersion,
        },
      ),
    );
    final data = response.data;
    if (data == null) {
      throw AppException(message: 'Tạo yêu cầu rút tiền thất bại');
    }
    final payload = data['data'] ?? data;
    return WalletWithdrawalModel.fromJson(payload as Map<String, dynamic>);
  }

  Future<String> uploadEvidenceImage(
    String filePath, {
    String folder = 'secondlife/withdrawals/disputes',
  }) async {
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath),
    });
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.mediaUpload,
      queryParameters: {'folder': folder},
      data: formData,
    );
    final data = response.data;
    final payload = data?['data'] ?? data;
    final url = payload is Map ? payload['url']?.toString() : null;
    if (url == null || url.isEmpty) {
      throw AppException(message: 'Tải ảnh minh chứng lên thất bại');
    }
    return url;
  }

  Future<void> reportWithdrawalIssue({
    required String withdrawalId,
    required String type,
    required String description,
    List<String> evidenceUrls = const [],
  }) async {
    await client.post<Map<String, dynamic>>(
      '${ApiEndpoints.walletWithdrawals}/$withdrawalId/disputes',
      data: {
        'type': type,
        'description': description,
        'evidenceUrls': evidenceUrls,
      },
    );
  }

  Future<void> requestWithdrawalException({
    required String withdrawalId,
    required String reason,
    List<String> evidenceUrls = const [],
  }) async {
    await client.post<Map<String, dynamic>>(
      ApiEndpoints.walletWithdrawalException(withdrawalId),
      data: {'reason': reason, 'evidenceUrls': evidenceUrls},
    );
  }

  Future<Map<String, String>> getWithdrawalBankConfirmation() async {
    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.walletWithdrawalBankConfirmation,
    );
    final payload = response.data?['data'] ?? response.data ?? {};
    return {
      'version': payload['version']?.toString() ?? 'withdrawal-bank-warning-v1',
      'text': payload['text']?.toString() ?? kOfficialBankWarningText,
    };
  }

  Future<void> confirmReceipt(String id) async {
    await client.post<Map<String, dynamic>>(
      '${ApiEndpoints.walletWithdrawals}/$id/received',
    );
  }

  Future<void> cancelWithdrawal(String withdrawalId) async {
    await client.post<Map<String, dynamic>>(
      '${ApiEndpoints.walletWithdrawals}/$withdrawalId/cancel',
    );
  }

  Future<bool> isDepositCompleted(String id) async {
    final response = await client.get<Map<String, dynamic>>(
      '${ApiEndpoints.walletDepositRequest}/$id',
    );
    final data = response.data;
    final result = data?['data'] ?? data;
    return result is Map && result['id'] == id && result['status'] == 'COMPLETED';
  }

  Future<Map<String, dynamic>> createDepositRequest(double amount) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.walletDepositRequest,
      data: {'amount': amount.toInt()},
    );
    final data = response.data;
    if (data == null) {
      throw AppException(message: 'Tạo yêu cầu nạp tiền thất bại');
    }
    final payload = data['data'] ?? data;
    return payload as Map<String, dynamic>;
  }
}
