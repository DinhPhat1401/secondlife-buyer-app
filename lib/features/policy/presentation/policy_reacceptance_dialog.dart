import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/policy_repository.dart';
import '../domain/policy_models.dart';
import 'terms_of_service_screen.dart';

class PolicyReacceptanceDialog extends ConsumerStatefulWidget {
  final Future<void> Function()? onLogout;

  const PolicyReacceptanceDialog({super.key, this.onLogout});

  static bool _isShowing = false;
  static bool get isShowing => _isShowing;

  static Future<void> show(BuildContext context) async {
    if (_isShowing) return;
    _isShowing = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        useRootNavigator: true,
        builder: (_) => const Dialog.fullscreen(
          child: PolicyReacceptanceDialog(),
        ),
      );
    } finally {
      _isShowing = false;
    }
  }

  @override
  ConsumerState<PolicyReacceptanceDialog> createState() =>
      _PolicyReacceptanceDialogState();
}

class _PolicyReacceptanceDialogState
    extends ConsumerState<PolicyReacceptanceDialog> {
  final ScrollController _scrollController = ScrollController();

  PolicyVersionModel? _loadedPolicy;
  String? _loadedVersionId;
  bool _loadingPolicy = false;
  String? _loadError;
  bool _accepted = false; // ALWAYS false by default — never auto-check!
  int _acceptedCount = 0;
  bool _loggingOut = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncWithPendingState();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _syncWithPendingState() {
    final consentState = ref.read(policyConsentNotifierProvider);
    if (consentState.offlineBlocked) return;

    if (consentState.pendingPolicies.isEmpty) {
      if (!consentState.isChecking && mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      return;
    }

    final currentPending = consentState.pendingPolicies.first;
    if (_loadedVersionId != currentPending.activePolicyVersionId &&
        !_loadingPolicy) {
      _loadPolicyVersion(currentPending.activePolicyVersionId);
    }
  }

  Future<void> _loadPolicyVersion(String versionId) async {
    setState(() {
      _loadingPolicy = true;
      _loadError = null;
      _loadedPolicy = null;
      _loadedVersionId = versionId;
      _accepted = false;
    });

    try {
      final policy = await ref
          .read(policyRepositoryProvider)
          .getPolicyVersion(versionId);
      if (!mounted) return;
      setState(() {
        _loadedPolicy = policy;
        _loadingPolicy = false;
        _loadError = null;
        _accepted = false;
      });
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingPolicy = false;
        _loadedPolicy = null;
        _loadError = e.toString().replaceFirst('Exception: ', '');
        _accepted = false;
      });
    }
  }

  Future<void> _handleRetry() async {
    final consentState = ref.read(policyConsentNotifierProvider);
    if (consentState.offlineBlocked || consentState.pendingPolicies.isEmpty) {
      await ref
          .read(policyConsentNotifierProvider.notifier)
          .checkPendingConsent(force: true);
      if (!mounted) return;
      final refreshed = ref.read(policyConsentNotifierProvider);
      if (!refreshed.offlineBlocked && refreshed.pendingPolicies.isNotEmpty) {
        await _loadPolicyVersion(
          refreshed.pendingPolicies.first.activePolicyVersionId,
        );
      } else if (!refreshed.requiresBlockingModal &&
          Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      return;
    }

    final currentPending = consentState.pendingPolicies.first;
    await _loadPolicyVersion(currentPending.activePolicyVersionId);
  }

  Future<void> _handleAccept() async {
    final policy = _loadedPolicy;
    if (!_accepted || policy == null) return;

    final ok = await ref
        .read(policyConsentNotifierProvider.notifier)
        .acceptPendingPolicy(policy.id);

    if (!mounted) return;
    final updatedState = ref.read(policyConsentNotifierProvider);

    if (ok) {
      setState(() {
        _acceptedCount++;
        _accepted = false;
        _loadedPolicy = null;
        _loadedVersionId = null;
      });

      if (!updatedState.requiresBlockingModal) {
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      } else if (updatedState.pendingPolicies.isNotEmpty) {
        await _loadPolicyVersion(
          updatedState.pendingPolicies.first.activePolicyVersionId,
        );
      }
      return;
    }

    // Handle 409 Conflict (version superseded while reading):
    // refresh active policy, uncheck checkbox, and notify user.
    if (updatedState.versionConflict) {
      setState(() {
        _accepted = false;
        _loadedPolicy = null;
        _loadedVersionId = null;
      });
      if (updatedState.pendingPolicies.isNotEmpty) {
        await _loadPolicyVersion(
          updatedState.pendingPolicies.first.activePolicyVersionId,
        );
      }
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text(
              'Phiên bản điều khoản vừa được cập nhật mới hơn. Vui lòng đọc và xác nhận lại.',
            ),
            backgroundColor: AppColors.warning,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _confirmAndLogout() async {
    if (_loggingOut) return;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.logout_rounded, color: AppColors.error, size: 22),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Từ chối và đăng xuất?',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: const Text(
          'Để bảo đảm quyền lợi pháp lý và an toàn giao dịch, bạn cần đồng ý với các điều khoản bắt buộc mới nhất. Nếu không đồng ý, hệ thống sẽ đăng xuất tài khoản khỏi thiết bị này.',
          style: TextStyle(height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Quay lại đọc'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _loggingOut = true);
    try {
      ref.read(policyConsentNotifierProvider.notifier).reset();
      if (widget.onLogout != null) {
        await widget.onLogout!();
      } else {
        await ref.read(authNotifierProvider.notifier).logout();
      }
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _loggingOut = false);
      }
    }
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return 'Theo ngày công bố chính thức';
    return DateFormat('dd/MM/yyyy').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PolicyConsentState>(policyConsentNotifierProvider, (prev, next) {
      if (!mounted) return;
      if (!next.requiresBlockingModal &&
          !next.isChecking &&
          !next.isSubmitting &&
          Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
        return;
      }
      if (!next.offlineBlocked && next.pendingPolicies.isNotEmpty) {
        final nextVersionId = next.pendingPolicies.first.activePolicyVersionId;
        if (nextVersionId != _loadedVersionId && !_loadingPolicy) {
          _loadPolicyVersion(nextVersionId);
        }
      }
    });

    final consentState = ref.watch(policyConsentNotifierProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final surfaceColor = isDark ? colorScheme.surface : Colors.white;
    final borderColor = isDark ? colorScheme.outlineVariant : AppColors.border;

    final pendingList = consentState.pendingPolicies;
    final currentPending = pendingList.isNotEmpty ? pendingList.first : null;
    final totalSteps = (_acceptedCount + pendingList.length).clamp(1, 99);
    final currentStep = (_acceptedCount + 1).clamp(1, totalSteps);
    final showOfflineError =
        consentState.offlineBlocked ||
        (_loadError != null && _loadedPolicy == null);

    return PopScope(
      canPop: false,
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: isDark
            ? colorScheme.surface
            : const Color(0xFFF8F9FA),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Sticky Header (no close button — mandatory gate)
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  border: Border(bottom: BorderSide(color: borderColor)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.gavel_rounded,
                        color: AppColors.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Cập nhật điều khoản bắt buộc',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (!showOfflineError && totalSteps > 1)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    'Điều khoản $currentStep/$totalSteps',
                                    style: const TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Vui lòng đọc kỹ và xác nhận đồng ý để tiếp tục sử dụng ứng dụng.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Main Content Area
              Expanded(
                child: showOfflineError
                    ? _buildNetworkErrorState(
                        context,
                        message:
                            _loadError ??
                            consentState.errorMessage ??
                            'Không thể tải điều khoản bắt buộc do lỗi kết nối mạng.',
                        isRetrying: consentState.isChecking || _loadingPolicy,
                      )
                    : (consentState.isChecking || _loadingPolicy) &&
                          _loadedPolicy == null
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(),
                              SizedBox(height: 14),
                              Text('Đang tải nội dung điều khoản mới nhất...'),
                            ],
                          ),
                        ),
                      )
                    : _loadedPolicy == null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _loggingOut
                                    ? Icons.logout_rounded
                                    : Icons.verified_user_outlined,
                                size: 40,
                                color: AppColors.primary,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _loggingOut
                                    ? 'Đang đăng xuất tài khoản...'
                                    : 'Đã hoàn tất xác nhận điều khoản.',
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    : _buildPolicyScrollBody(
                        context,
                        policy: _loadedPolicy!,
                        pending: currentPending,
                        consentState: consentState,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        isDark: isDark,
                      ),
              ),

              // Sticky Action Footer (only when policy loaded cleanly)
              if (!showOfflineError && _loadedPolicy != null)
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  decoration: BoxDecoration(
                    color: surfaceColor,
                    border: Border(top: BorderSide(color: borderColor)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 8,
                        offset: const Offset(0, -2),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PolicyConsentCheckbox(
                        value: _accepted,
                        onChanged: (value) {
                          if (consentState.isSubmitting) return;
                          setState(() => _accepted = value);
                        },
                        onOpenPolicy: () {
                          if (_scrollController.hasClients) {
                            _scrollController.animateTo(
                              0,
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOut,
                            );
                          }
                        },
                        prefixText:
                            'Tôi xác nhận đã đọc, hiểu và đồng ý với ',
                        linkText: _loadedPolicy!.title,
                        suffixText:
                            ' (Phiên bản ${_loadedPolicy!.version}).',
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 46,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: (_accepted && !consentState.isSubmitting)
                              ? _handleAccept
                              : null,
                          child: consentState.isSubmitting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Tôi đồng ý và tiếp tục',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 40,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.error,
                            side: BorderSide(
                              color: AppColors.error.withValues(alpha: 0.4),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed:
                              (consentState.isSubmitting || _loggingOut)
                              ? null
                              : _confirmAndLogout,
                          icon: const Icon(Icons.logout_rounded, size: 18),
                          label: const Text('Đăng xuất'),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNetworkErrorState(
    BuildContext context, {
    required String message,
    required bool isRetrying,
  }) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.wifi_off_rounded,
                  size: 44,
                  color: AppColors.error,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Không thể tải điều khoản bắt buộc',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Bạn không thể bỏ qua bước xác nhận điều khoản khi ngoại tuyến. Vui lòng kiểm tra kết nối mạng và thử lại hoặc đăng xuất.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.textMuted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 46,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: isRetrying ? null : _handleRetry,
                icon: isRetrying
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.refresh_rounded, size: 18),
                label: const Text(
                  'Thử lại',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 44,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: BorderSide(
                    color: AppColors.error.withValues(alpha: 0.4),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _loggingOut ? null : _confirmAndLogout,
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Đăng xuất'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPolicyScrollBody(
    BuildContext context, {
    required PolicyVersionModel policy,
    required PolicyAcceptanceStatusModel? pending,
    required PolicyConsentState consentState,
    required Color surfaceColor,
    required Color borderColor,
    required bool isDark,
  }) {
    final theme = Theme.of(context);
    final effectiveSummary =
        policy.changeSummary ?? pending?.changeSummary;
    final audience = policy.audience.isNotEmpty
        ? policy.audience
        : (pending?.audience ?? 'ALL_USERS');

    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (consentState.errorMessage != null &&
              consentState.errorMessage!.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: consentState.versionConflict
                    ? AppColors.warning.withValues(alpha: 0.14)
                    : AppColors.error.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: consentState.versionConflict
                      ? AppColors.warning.withValues(alpha: 0.45)
                      : AppColors.error.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    consentState.versionConflict
                        ? Icons.update_rounded
                        : Icons.warning_amber_rounded,
                    size: 20,
                    color: consentState.versionConflict
                        ? AppColors.warning
                        : AppColors.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      consentState.errorMessage!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Metadata Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  policy.title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Phiên bản ${policy.version}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        PolicyLabels.audienceLabel(audience),
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        PolicyLabels.policyTypeLabel(policy.policyType),
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Divider(height: 1, color: borderColor),
                const SizedBox(height: 8),
                PolicyMetaRow(
                  icon: Icons.schedule_rounded,
                  label: 'Ngày công bố:',
                  value: _formatDate(policy.publishedAt ?? policy.updatedAt),
                ),
                const SizedBox(height: 4),
                PolicyMetaRow(
                  icon: Icons.event_available_rounded,
                  label: 'Ngày hiệu lực:',
                  value: _formatDate(policy.effectiveAt),
                ),
              ],
            ),
          ),

          if (effectiveSummary != null &&
              effectiveSummary.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            PolicyChangeSummaryBox(summary: effectiveSummary),
          ],

          const SizedBox(height: 12),
          PolicyMarkdownView(
            markdown: policy.contentMarkdown,
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            isDark: isDark,
          ),
        ],
      ),
    );
  }
}
