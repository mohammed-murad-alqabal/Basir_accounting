import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

/// خدمة المصادقة السحابية عبر Supabase
///
/// تدير عمليات المصادقة باستخدام Supabase Auth.
class SupabaseAuthService {
  /// المنشئ
  SupabaseAuthService({required this.supabaseClient});

  /// عميل Supabase
  final SupabaseClient supabaseClient;

  /// دفق التغييرات في حالة المصادقة
  Stream<AuthState> get onAuthStateChange =>
      supabaseClient.auth.onAuthStateChange;

  /// الحصول على المستخدم الحالي
  User? get currentUser => supabaseClient.auth.currentUser;

  /// هل المستخدم مسجل دخوله؟
  bool get isLoggedIn => currentUser != null;

  /// ينشئ حساباً عبر Supabase Auth باستخدام البريد وكلمة المرور، ويضمّن اسم العرض ضمن بيانات التسجيل ثم يعيد استجابة المصادقة.
  Future<AuthResponse> createAccount({
    required String email,
    required String password,
    String? displayName,
  }) async => supabaseClient.auth.signUp(
    email: email,
    password: password,
    data: {'display_name': displayName},
  );

  /// يرسل البريد الإلكتروني وكلمة المرور إلى Supabase Auth للتحقق منهما وبدء جلسة مصادقة، ثم يعيد استجابة المصادقة.
  Future<AuthResponse> login({
    required String email,
    required String password,
  }) async =>
      supabaseClient.auth.signInWithPassword(email: email, password: password);

  /// يطلب من Supabase Auth إنهاء جلسة المستخدم الحالية عبر signOut، وينتظر اكتمال طلب تسجيل الخروج.
  Future<void> logout() async {
    await supabaseClient.auth.signOut();
  }

  /// يطلب من Supabase Auth إرسال إجراء إعادة تعيين كلمة المرور إلى البريد المحدد، وينتظر اكتمال الطلب.
  Future<void> resetPassword(String email) async {
    await supabaseClient.auth.resetPasswordForEmail(email);
  }

  /// يرسل سمات تحديث كلمة المرور والبيانات الاختيارية إلى Supabase Auth، ثم يعيد استجابة تحديث المستخدم الناتجة عن الطلب.
  Future<UserResponse> updateUser({
    String? password,
    Map<String, dynamic>? data,
  }) async => supabaseClient.auth.updateUser(
    UserAttributes(password: password, data: data),
  );
}
