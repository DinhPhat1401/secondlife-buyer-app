import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/sl_button.dart';
import '../../../shared/widgets/sl_text_field.dart';
import 'auth_providers.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  String? _gender;
  bool _acceptedTerms = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;

    final success = await ref
        .read(authNotifierProvider.notifier)
        .register(
          fullName: _nameController.text,
          email: _emailController.text,
          password: _passwordController.text,
          phone: _normalizePhone(_phoneController.text),
          gender: _gender,
        );

    if (success && mounted) {
      try {
        await ref
            .read(authNotifierProvider.notifier)
            .sendEmailOtp(_emailController.text);
      } catch (_) {}
      if (mounted) {
        context.go('/verify-email', extra: _emailController.text);
      }
    } else if (mounted) {
      final error = ref.read(authNotifierProvider).errorMessage;
      if (error != null) {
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

  String _normalizePhone(String input) {
    final compact = input.replaceAll(RegExp(r'\s+'), '');
    return compact.startsWith('+84') ? '0${compact.substring(3)}' : compact;
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Đăng ký tài khoản')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: 24.0,
              vertical: 16.0,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Tham gia SecondLife',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Khám phá đồ gia dụng thanh lý đã qua thẩm định, bảo vệ thanh toán Escrow 48h',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 28),

                  // Full Name
                  SlTextField(
                    label: 'Họ và tên *',
                    hint: 'Nguyễn Văn An',
                    controller: _nameController,
                    prefixIcon: const Icon(
                      Icons.person_outline_rounded,
                      color: AppColors.textMuted,
                    ),
                    validator: (v) {
                      final fullName = v?.trim() ?? '';
                      if (fullName.length < 2 || fullName.length > 100) {
                        return 'Họ tên phải từ 2 đến 100 ký tự';
                      }
                      if (RegExp(r'\d').hasMatch(fullName) ||
                          fullName.split(RegExp(r'\s+')).length < 2) {
                        return 'Họ và tên cần ít nhất 2 từ và không chứa số';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 18),

                  // Email
                  SlTextField(
                    label: 'Email *',
                    hint: 'ban@gmail.com',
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

                  // Phone
                  SlTextField(
                    label: 'Số điện thoại *',
                    hint: '0912345678',
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    prefixIcon: const Icon(
                      Icons.phone_outlined,
                      color: AppColors.textMuted,
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty)
                        return 'Vui lòng nhập số điện thoại';
                      final regex = RegExp(r'^(0|\+84)(3|5|7|8|9)[0-9]{8}$');
                      if (!regex.hasMatch(
                        v.trim().replaceAll(RegExp(r'\s+'), ''),
                      )) {
                        return 'Số điện thoại không đúng định dạng';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 18),

                  Text(
                    'Giới tính (không bắt buộc)',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children:
                        [('MALE', 'Nam'), ('FEMALE', 'Nữ'), ('OTHER', 'Khác')]
                            .map(
                              (option) => ChoiceChip(
                                label: Text(option.$2),
                                selected: _gender == option.$1,
                                onSelected: (selected) => setState(() {
                                  _gender = selected ? option.$1 : null;
                                }),
                              ),
                            )
                            .toList(),
                  ),
                  const SizedBox(height: 18),

                  // Password
                  SlTextField(
                    label: 'Mật khẩu *',
                    hint: 'Tối thiểu 8 ký tự',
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
                      if (v.length > 72 ||
                          !RegExp(
                            r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[^A-Za-z0-9]).{8,}$',
                          ).hasMatch(v)) {
                        return 'Cần ít nhất 8 ký tự gồm chữ hoa, chữ thường, số và ký tự đặc biệt';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 18),
                  SlTextField(
                    label: 'Xác nhận mật khẩu *',
                    hint: 'Nhập lại mật khẩu',
                    controller: _confirmPasswordController,
                    obscureText: _obscureConfirmPassword,
                    prefixIcon: const Icon(
                      Icons.lock_outline_rounded,
                      color: AppColors.textMuted,
                    ),
                    suffixIcon: IconButton(
                      tooltip: _obscureConfirmPassword
                          ? 'Hiện mật khẩu'
                          : 'Ẩn mật khẩu',
                      icon: Icon(
                        _obscureConfirmPassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: AppColors.textMuted,
                      ),
                      onPressed: () => setState(
                        () =>
                            _obscureConfirmPassword = !_obscureConfirmPassword,
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty)
                        return 'Vui lòng xác nhận mật khẩu';
                      if (value != _passwordController.text)
                        return 'Mật khẩu xác nhận không khớp';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  FormField<bool>(
                    initialValue: _acceptedTerms,
                    validator: (_) => _acceptedTerms
                        ? null
                        : 'Vui lòng đồng ý với Quy chế hoạt động và Cam kết Escrow',
                    builder: (field) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CheckboxListTile(
                          value: _acceptedTerms,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: const Text(
                            'Tôi đồng ý với Quy chế hoạt động & Cam kết kiểm định Escrow của SecondLife.',
                          ),
                          onChanged: (value) => setState(() {
                            _acceptedTerms = value ?? false;
                            field.didChange(_acceptedTerms);
                          }),
                        ),
                        if (field.hasError)
                          Padding(
                            padding: const EdgeInsets.only(left: 12),
                            child: Text(
                              field.errorText!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Submit
                  SlButton(
                    text: 'Tạo tài khoản',
                    isLoading: authState.status == AuthStatus.loading,
                    onPressed: _handleRegister,
                  ),
                  const SizedBox(height: 20),

                  // Login redirect
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Đã có tài khoản? ',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      GestureDetector(
                        onTap: () => context.pop(),
                        child: Text(
                          'Đăng nhập ngay',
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
