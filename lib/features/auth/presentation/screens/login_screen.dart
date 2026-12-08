// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:basir_accounting_system/core/assets/app_logo.dart';
import 'package:basir_accounting_system/core/extensions/context_extensions.dart';
import 'package:basir_accounting_system/core/theme/services/icon_customization_service.dart';
import 'package:basir_accounting_system/core/theme/tokens/index.dart';
import 'package:basir_accounting_system/features/auth/presentation/providers/auth_provider.dart';
import 'package:basir_accounting_system/shared/widgets/index.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// الشاشة الموحدة لتسجيل الدخول
/// تحتوي على (الدولة، اللغة، الشركة، رقم الموبايل، وكلمة المرور)
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();

  // وحدات التحكم
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  // المتغيرات لحالة القوائم المنسدلة
  String _selectedCountry = 'Yemen';
  String _selectedLanguage = 'ar';
  String? _selectedCompany;

  bool _isLoading = false;
  bool _keepLoggedIn = true;
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  // البيانات الوهمية للقوائم (سيتم ربطها بقواعد البيانات لاحقاً)
  final Map<String, String> _countries = {
    'Yemen': 'اليمن (+967)',
    'Saudi Arabia': 'السعودية (+966)',
    'Egypt': 'مصر (+20)',
    'UAE': 'الإمارات (+971)',
  };

  final Map<String, String> _languages = {'ar': 'العربية', 'en': 'English'};

  final List<String> _companies = [
    'الشركة الرئيسية (المركز الإداري)',
    'فرع الرياض',
    'فرع جدة',
  ];

  @override
  void initState() {
    super.initState();
    _selectedCompany = _companies.first;
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (_isLoading) return;

    if (_autovalidateMode == AutovalidateMode.disabled) {
      setState(() => _autovalidateMode = AutovalidateMode.onUserInteraction);
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isLoading = true);

    try {
      // إرسال رقم الموبايل كاسم مستخدم لخدمة المصادقة
      final authService = ref.read(authServiceProvider);
      final success = await authService.login(
        _phoneController.text,
        _passwordController.text,
      );

      if (!success) {
        if (!mounted) return;
        throw Exception(context.l10n.errLoginFailed);
      }

      await authService.setKeepLoggedIn(keepLoggedIn: _keepLoggedIn);

      if (!mounted) return;
      AppSnackbar.showSuccess(context, context.l10n.msgLoginSuccess);

      if (!mounted) return;
      await Navigator.of(context).pushReplacementNamed('/dashboard');
    } on Exception {
      if (!mounted) return;
      AppSnackbar.showError(context, context.l10n.errLoginFailed);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleGuestLogin() async {
    if (_isLoading) return;

    setState(() => _isLoading = true);
    try {
      await ref.read(authServiceProvider).loginAsGuest();

      if (!mounted) return;
      await Navigator.of(context).pushReplacementNamed('/dashboard');
    } on Exception {
      if (!mounted) return;
      AppSnackbar.showError(context, context.l10n.errLoginFailed);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appIcons = ref.watch(appIconsProvider);

    return GlassScaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: Spacing.lg,
            vertical: Spacing.xxl,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // الشعار
              Semantics(
                label: context.l10n.dashboardBasirSystemTitle,
                image: true,
                child: const BasirLogo(size: 100),
              ),
              const SizedBox(height: Spacing.lg),

              // العنوان
              Text(
                'مرحباً بك في بصير',
                style: AppTextStyles.headlineSmall.copyWith(
                  fontWeight: FontWeights.bold,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: Spacing.xs),
              Text(
                'تسجيل الدخول إلى حسابك',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: Spacing.xl),

              // نموذج تسجيل الدخول الموحد
              Form(
                key: _formKey,
                autovalidateMode: _autovalidateMode,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. الصف الأول: الدولة واللغة
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // قائمة الدولة
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: _selectedCountry,
                          decoration: InputDecoration(
                            labelText: 'الدولة',
                            prefixIcon: const Icon(Icons.public_outlined),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8.0),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: Spacing.sm,
                            ),
                          ),
                          items: _countries.entries.map((e) {
                            return DropdownMenuItem(
                              value: e.key,
                              child: Text(
                                e.value,
                                style: const TextStyle(fontSize: 13),
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null)
                              setState(() => _selectedCountry = val);
                          },
                        ),
                        const SizedBox(height: Spacing.lg),
                        // قائمة اللغة
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: _selectedLanguage,
                          decoration: InputDecoration(
                            labelText: 'اللغة',
                            prefixIcon: const Icon(Icons.language_outlined),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8.0),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: Spacing.sm,
                            ),
                          ),
                          items: _languages.entries.map((e) {
                            return DropdownMenuItem(
                              value: e.key,
                              child: Text(
                                e.value,
                                style: const TextStyle(fontSize: 13),
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null)
                              setState(() => _selectedLanguage = val);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: Spacing.lg),

                    // 2. قائمة اختيار الشركة/قاعدة البيانات
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      value: _selectedCompany,
                      decoration: InputDecoration(
                        labelText: 'الشركة / قاعدة البيانات',
                        prefixIcon: const Icon(Icons.business_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8.0),
                        ),
                      ),
                      items: _companies.map((company) {
                        return DropdownMenuItem(
                          value: company,
                          child: Text(
                            company,
                            style: const TextStyle(fontSize: 14),
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        setState(() => _selectedCompany = val);
                      },
                    ),
                    const SizedBox(height: Spacing.lg),

                    // 3. حقل رقم الموبايل
                    AppTextField(
                      label: 'رقم الموبايل',
                      hint: 'أدخل رقم الموبايل...',
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      prefixIcon: Icon(appIcons.phone, size: IconSizes.sm),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'الرجاء إدخال رقم الموبايل';
                        }
                        if (value.length < 6) {
                          return 'رقم الموبايل غير صالح';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: Spacing.lg),

                    // 4. حقل كلمة المرور
                    AppTextField(
                      label: context.l10n.labelPassword,
                      hint: context.l10n.hintEnterPassword,
                      controller: _passwordController,
                      obscureText: true,
                      prefixIcon: Icon(appIcons.lock, size: IconSizes.sm),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return context.l10n.errEmptyField;
                        }
                        return null;
                      },
                    ),

                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _keepLoggedIn,
                      onChanged: _isLoading
                          ? null
                          : (value) {
                              setState(() => _keepLoggedIn = value ?? false);
                            },
                      title: Text(context.l10n.labelRememberMe),
                    ),

                    // 5. رابط "نسيت كلمة المرور؟"
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: () {
                          Navigator.of(context).pushNamed('/forgot-password');
                        },
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 0,
                            vertical: Spacing.md,
                          ),
                        ),
                        child: Text(
                          context.l10n.forgotPassword,
                          style: TextStyle(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: Spacing.sm),

                    // زر تسجيل الدخول
                    AppEnhancedButton(
                      width: double.infinity,
                      label: context.l10n.loginTitle,
                      onPressed: _handleLogin,
                      isLoading: _isLoading,
                      icon: appIcons.login,
                    ),
                    const SizedBox(height: Spacing.md),
                    AppEnhancedButton(
                      width: double.infinity,
                      type: AppEnhancedButtonType.secondary,
                      label: context.l10n.loginGuest,
                      onPressed: _isLoading ? null : _handleGuestLogin,
                      isLoading: _isLoading,
                    ),
                    const SizedBox(height: Spacing.xl),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
