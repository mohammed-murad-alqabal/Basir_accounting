import 'package:basir_accounting_system/features/settings/domain/entities/profile.dart';

/// مستودع بيانات الملف الشخصي
abstract class ProfileRepository {
  /// الحصول على الملف الشخصي
  Future<Profile?> getProfile();

  /// يحفظ بيانات الملف الشخصي الممررة إلى المستودع ضمن واجهته المخصصة لإدارة ملف المستخدم.
  Future<void> saveProfile(Profile profile);

  /// يحذف بيانات الملف الشخصي من خلال واجهة المستودع المخصصة لإدارة ملف المستخدم.
  Future<void> deleteProfile();
}
