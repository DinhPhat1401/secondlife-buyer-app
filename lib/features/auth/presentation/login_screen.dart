import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/sl_button.dart';
import '../../../shared/widgets/sl_text_field.dart';
import '../../policy/data/policy_repository.dart';
import '../../policy/domain/policy_models.dart';
import '../../policy/presentation/terms_of_service_screen.dart';
import 'auth_providers.dart';
import 'widgets/google_policy_consent_sheet.dart';
import 'widgets/google_sign_in_button.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _acceptedTerms = false;
  bool _showTermsError = false;
  bool _isGoogleLoading = false;
  PolicyVersionModel? _activePolicy;

  @override
  void initState() {
    super.initState();
    _prefetchPolicy();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final error = ref.read(authNotifierProvider).errorMessage;
      if (error != null && error.contains('hết hạn')) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<PolicyVersionModel?> _prefetchPolicy({bool forceRefresh = false}) async {
    try {
      final policy = await ref
          .read(policyRepositoryProvider)
          .getCurrentPolicy(forceRefresh: forceRefresh);
      if (mounted) {
        setState(() => _activePolicy = policy);
      }
      return policy;
    } catch (_) {
      return null;
    }
  }

  Future<void> _handleLogin() async {
    final formValid = _formKey.currentState!.validate();
    if (!_acceptedTerms) {
      setState(() => _showTermsError = true);
    }
    if (!formValid || !_acceptedTerms) return;

    final policy = _activePolicy ?? await _prefetchPolicy(forceRefresh: true);
    if (policy == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Không thể tải phiên bản Điều khoản sử dụng hiện hành. Vui lòng thử lại.',
            ),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    final success = await ref
        .read(authNotifierProvider.notifier)
        .login(
          email: _emailController.text,
          password: _passwordController.text,
          acceptTerms: true,
          acceptedPolicyVersionId: policy.id,
        );

    if (success && mounted) {
      setState(() {
        _acceptedTerms = false;
        _showTermsError = false;
      });
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/home');
      }
    } else if (mounted) {
      final error = ref.read(authNotifierProvider).errorMessage;
      if (error != null && error.toLowerCase().contains('chính sách')) {
        await _prefetchPolicy(forceRefresh: true);
        if (mounted) {
          setState(() => _acceptedTerms = false);
        }
      }
      if (error != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _handleGoogleLogin() async {
    final authState = ref.read(authNotifierProvider);
    if (_isGoogleLoading || authState.status == AuthStatus.loading) return;

    setState(() => _isGoogleLoading = true);
    try {
      final outcome = await ref
          .read(googleAuthServiceProvider)
          .signInAndGetIdToken();
      if (!mounted) return;
      if (outcome.isCancelled || outcome.idToken == null) {
        return;
      }

      var policy = _activePolicy ?? await _prefetchPolicy(forceRefresh: true);
      if (!mounted) return;
      if (policy == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Không thể tải phiên bản Điều khoản sử dụng hiện hành. Vui lòng thử lại.',
            ),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }

      if (!_acceptedTerms) {
        setState(() => _isGoogleLoading = false);
        final accepted = await showGooglePolicyConsentSheet(
          context: context,
          policy: policy,
        );
        if (!mounted || !accepted) return;
        setState(() {
          _acceptedTerms = true;
          _showTermsError = false;
          _isGoogleLoading = true;
        });
      }

      await _submitGoogleLogin(idToken: outcome.idToken!, policy: policy);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isGoogleLoading = false);
      }
    }
  }

  Future<void> _submitGoogleLogin({
    required String idToken,
    required PolicyVersionModel policy,
    bool allowPolicyRetry = true,
  }) async {
    final success = await ref
        .read(authNotifierProvider.notifier)
        .loginWithGoogle(
          idToken: idToken,
          acceptTerms: true,
          acceptedPolicyVersionId: policy.id,
        );

    if (!mounted) return;
    if (success) {
      setState(() {
        _acceptedTerms = false;
        _showTermsError = false;
      });
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/home');
      }
      return;
    }

    final latestAuthState = ref.read(authNotifierProvider);
    final error = latestAuthState.errorMessage;
    final isPolicyOutdated =
        latestAuthState.errorStatusCode == 409 ||
        (error != null && error.toLowerCase().contains('chính sách'));

    if (isPolicyOutdated && allowPolicyRetry) {
      final refreshedPolicy = await _prefetchPolicy(forceRefresh: true);
      if (!mounted) return;
      setState(() {
        _acceptedTerms = false;
        _isGoogleLoading = false;
      });
      if (refreshedPolicy != null) {
        final accepted = await showGooglePolicyConsentSheet(
          context: context,
          policy: refreshedPolicy,
          noticeMessage:
              'Điều khoản sử dụng đã được cập nhật lên phiên bản mới. Vui lòng xác nhận để tiếp tục đăng nhập.',
        );
        if (!mounted || !accepted) return;
        setState(() {
          _acceptedTerms = true;
          _showTermsError = false;
          _isGoogleLoading = true;
        });
        await _submitGoogleLogin(
          idToken: idToken,
          policy: refreshedPolicy,
          allowPolicyRetry: false,
        );
        return;
      }
    }

    if (error != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _showServerUrlDialog() {
    final controller = TextEditingController(text: AppConfig.baseUrl);
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          title: const Text(
            'Cấu hình URL Máy chủ',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Nhập địa chỉ máy chủ backend hoặc chọn nhanh:',
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                decoration: const InputDecoration(
                  labelText: 'Base URL',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    avatar: const Icon(
                      Icons.cloud_done_outlined,
                      size: 14,
                      color: AppColors.primary,
                    ),
                    label: const Text(
                      'Render Deploy (Mặc định)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onPressed: () =>
                        controller.text = AppConfig.defaultProductionUrl,
                  ),
                  ActionChip(
                    avatar: const Icon(
                      Icons.flash_on,
                      size: 14,
                      color: AppColors.textSecondary,
                    ),
                    label: const Text(
                      'Ngrok (Dự phòng)',
                      style: TextStyle(fontSize: 12),
                    ),
                    onPressed: () =>
                        controller.text = AppConfig.fallbackNgrokUrl,
                  ),
                  ActionChip(
                    avatar: const Icon(
                      Icons.usb,
                      size: 14,
                      color: AppColors.textSecondary,
                    ),
                    label: const Text(
                      'ADB USB (127.0.0.1)',
                      style: TextStyle(fontSize: 12),
                    ),
                    onPressed: () => controller.text = 'http://127.0.0.1:8080',
                  ),
                  ActionChip(
                    avatar: const Icon(
                      Icons.phone_android,
                      size: 14,
                      color: AppColors.textSecondary,
                    ),
                    label: const Text(
                      'Emulator (10.0.2.2)',
                      style: TextStyle(fontSize: 12),
                    ),
                    onPressed: () => controller.text = 'http://10.0.2.2:8080',
                  ),
                ],
              ),
            ],
          ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              onPressed: () async {
                final url = controller.text.trim();
                if (url.isNotEmpty) {
                  await AppConfig.setCustomBaseUrl(url);
                  ref.read(apiClientProvider).updateBaseUrl(AppConfig.baseUrl);
                  if (dialogCtx.mounted) {
                    Navigator.pop(dialogCtx);
                  }
                  if (mounted) {
                    setState(() {});
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Đã cập nhật máy chủ: ${AppConfig.baseUrl}',
                        ),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                }
              },
              child: const Text('Lưu'),
            ),
          ],
        );
      },
    ).whenComplete(() {
      Future<void>.delayed(
        const Duration(milliseconds: 300),
        controller.dispose,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: 24.0,
              vertical: 20.0,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo & Brand Identity Hero
                  Column(
                    children: [
                      GestureDetector(
                        onLongPress: _showServerUrlDialog,
                        child: Container(
                          width: 96,
                          height: 96,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFAF8F5),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: AppColors.border.withValues(alpha: 0.9),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.06),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.asset(
                              'assets/images/logo.png',
                              width: 76,
                              height: 76,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => Container(
                                color: AppColors.primaryLight,
                                child: const Icon(
                                  Icons.shopping_bag_outlined,
                                  size: 44,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.22),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.verified_outlined,
                              size: 13,
                              color: AppColors.primary,
                            ),
                            SizedBox(width: 5),
                            Text(
                              'ĐÃ XÁC THỰC',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'SecondLife Mua Sắm',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Hệ sinh thái đồ gia dụng kiểm định an toàn',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        width: 44,
                        height: 3.5,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),

                  // Email
                  SlTextField(
                    label: 'Email',
                    hint: 'user@secondlife.vn',
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    prefixIcon: const Icon(
                      Icons.email_outlined,
                      color: AppColors.textMuted,
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty)
                        return 'Vui lòng nhập email';
                      if (!RegExp(
                        r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                      ).hasMatch(v.trim())) {
                        return 'Email không đúng định dạng';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 18),

                  // Password
                  SlTextField(
                    label: 'Mật khẩu',
                    hint: '••••••••',
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    prefixIcon: const Icon(
                      Icons.lock_outline_rounded,
                      color: AppColors.textMuted,
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: AppColors.textMuted,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty)
                        return 'Vui lòng nhập mật khẩu';
                      if (v.length > 72)
                        return 'Mật khẩu không được vượt quá 72 ký tự';
                      return null;
                    },
                  ),
                  const SizedBox(height: 8),

                  // Forgot Password
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () {
                        context.push('/forgot-password');
                      },
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: AppColors.primary,
                      ),
                      child: const Text('Quên mật khẩu?'),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Policy Acceptance Checkbox (default unchecked)
                  PolicyConsentCheckbox(
                    value: _acceptedTerms,
                    onChanged: (v) => setState(() {
                      _acceptedTerms = v;
                      if (v) _showTermsError = false;
                    }),
                    onOpenPolicy: () => context.push(
                      '/terms-of-service',
                      extra: _activePolicy,
                    ),
                    prefixText: 'Tôi xác nhận đã đọc và đồng ý với ',
                    linkText: 'Điều khoản sử dụng và Quy chế hoạt động',
                    suffixText: _activePolicy != null
                        ? ' hiện hành của SecondLife (Phiên bản ${_activePolicy!.version}).'
                        : ' hiện hành của SecondLife.',
                    errorText: _showTermsError && !_acceptedTerms
                        ? 'Bạn cần xác nhận đồng ý với Điều khoản sử dụng và Quy chế hoạt động hiện hành của SecondLife.'
                        : null,
                  ),
                  const SizedBox(height: 16),

                  // Submit Button
                  SlButton(
                    text: 'Đăng nhập',
                    isLoading:
                        !_isGoogleLoading &&
                        authState.status == AuthStatus.loading,
                    onPressed: _isGoogleLoading ? null : _handleLogin,
                  ),
                  const SizedBox(height: 18),

                  // Divider
                  Row(
                    children: [
                      const Expanded(child: Divider(color: AppColors.border)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          'Hoặc',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.textMuted),
                        ),
                      ),
                      const Expanded(child: Divider(color: AppColors.border)),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Google Sign-In Button
                  GoogleSignInButton(
                    isLoading: _isGoogleLoading,
                    onPressed: authState.status == AuthStatus.loading
                        ? null
                        : _handleGoogleLogin,
                  ),
                  const SizedBox(height: 24),

                  // Register link
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Chưa có tài khoản? ',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      GestureDetector(
                        onTap: () => context.push('/register'),
                        child: Text(
                          'Đăng ký ngay',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                            fontFamily: Theme.of(
                              context,
                            ).textTheme.bodyMedium?.fontFamily,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (kDebugMode) ...[
                    const SizedBox(height: 20),

                    // Backend URL config button (debug builds only)
                    Center(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: _showServerUrlDialog,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 320),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.dns_outlined,
                                size: 14,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  AppConfig.baseUrl,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textMuted,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.tune,
                                size: 12,
                                color: AppColors.textMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
