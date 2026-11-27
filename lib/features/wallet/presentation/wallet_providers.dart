import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/wallet_repository.dart';
import '../domain/wallet_models.dart';

final walletRepositoryProvider = Provider<WalletRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return WalletRepository(client: client);
});

class SellerWalletState {
  final SellerWalletModel? wallet;
  final List<WalletTransactionModel> transactions;
  final List<WalletWithdrawalModel> withdrawals;
  final bool isLoading;
  final bool isSubmittingWithdrawal;
  final String? errorMessage;
  final String? successMessage;

  const SellerWalletState({
    this.wallet,
    this.transactions = const [],
    this.withdrawals = const [],
    this.isLoading = false,
    this.isSubmittingWithdrawal = false,
    this.errorMessage,
    this.successMessage,
  });

  SellerWalletState copyWith({
    SellerWalletModel? wallet,
    List<WalletTransactionModel>? transactions,
    List<WalletWithdrawalModel>? withdrawals,
    bool? isLoading,
    bool? isSubmittingWithdrawal,
    String? errorMessage,
    String? successMessage,
  }) {
    return SellerWalletState(
      wallet: wallet ?? this.wallet,
      transactions: transactions ?? this.transactions,
      withdrawals: withdrawals ?? this.withdrawals,
      isLoading: isLoading ?? this.isLoading,
      isSubmittingWithdrawal: isSubmittingWithdrawal ?? this.isSubmittingWithdrawal,
      errorMessage: errorMessage,
      successMessage: successMessage,
    );
  }
}

class SellerWalletNotifier extends Notifier<SellerWalletState> {
  @override
  SellerWalletState build() {
    final userId = ref.watch(authNotifierProvider.select((s) => s.user?.id));
    if (userId != null && userId.isNotEmpty) {
      Future.microtask(() => loadWalletData());
      return const SellerWalletState(isLoading: true);
    }
    return const SellerWalletState();
  }

  WalletRepository get _repository => ref.read(walletRepositoryProvider);

  Future<void> loadWalletData() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final wallet = await _repository.getMyWallet();
      final txs = await _repository.getTransactions();
      final wds = await _repository.getWithdrawals();
      state = state.copyWith(
        wallet: wallet,
        transactions: txs,
        withdrawals: wds,
        isLoading: false,
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'KhÃ´ng thá»ƒ táº£i dá»¯ liá»‡u vÃ­. Vui lÃ²ng thá»­ láº¡i.',
      );
    }
  }

  Future<bool> requestWithdrawal({
    required double amount,
    required String bankCode,
    required String accountNumber,
    required String accountHolderName,
    required String bankName,
    required String idempotencyKey,
    required String warningVersion,
  }) async {
    if (amount < 10000) {
      state = state.copyWith(errorMessage: 'Minimum withdrawal is 10,000 VND.');
      return false;
    }
    if (state.wallet != null && amount > state.wallet!.balance) {
      state = state.copyWith(errorMessage: 'Available balance is insufficient.');
      return false;
    }
    state = state.copyWith(isSubmittingWithdrawal: true, errorMessage: null);
    try {
      await _repository.requestWithdrawal(
        amount: amount,
        bankCode: bankCode,
        accountNumber: accountNumber,
        accountHolderName: accountHolderName,
        bankName: bankName,
        idempotencyKey: idempotencyKey,
        warningVersion: warningVersion,
      );
      await loadWalletData();
      state = state.copyWith(
        isSubmittingWithdrawal: false,
        successMessage: 'Withdrawal request sent. Staff is expected to process it within 1-3 business days.',
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isSubmittingWithdrawal: false,
        errorMessage: 'Gá»­i yÃªu cáº§u rÃºt tiá»n tháº¥t báº¡i: ${e.toString()}',
      );
      return false;
    }
  }

  Future<bool> reportWithdrawalIssue({required String withdrawalId, required String type, required String description}) async {
    try {
      await _repository.reportWithdrawalIssue(withdrawalId: withdrawalId, type: type, description: description);
      await loadWalletData();
      return true;
    } catch (_) { return false; }
  }

  Future<bool> cancelWithdrawal(String withdrawalId) async {
    try { await _repository.cancelWithdrawal(withdrawalId); await loadWalletData(); return true; }
    catch (_) { return false; }
  }
}

final sellerWalletNotifierProvider =
    NotifierProvider<SellerWalletNotifier, SellerWalletState>(
  SellerWalletNotifier.new,
);

class HideWalletBalanceNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;
}

final hideWalletBalanceProvider =
    NotifierProvider<HideWalletBalanceNotifier, bool>(
  HideWalletBalanceNotifier.new,
);
