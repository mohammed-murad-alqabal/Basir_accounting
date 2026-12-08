import 'package:basir_accounting_system/features/users/domain/entities/user.dart';

/// واجهة مستودع المستخدمين
abstract class UserRepository {
  /// تسترجع قائمة المستخدمين المتاحة من المستودع لاستخدامها في عرض بيانات المستخدمين
  Future<List<User>> getAllUsers();

  /// جلب مستخدم بواسطة المعرف
  Future<User?> getUserById(String id);

  /// جلب مستخدم بواسطة اسم المستخدم
  Future<User?> getUserByUsername(String username);

  /// تنشئ سجلاً للمستخدم في المستودع باستخدام بيانات المستخدم وكلمة المرور المقدمتين
  Future<void> createUser(User user, String password);

  /// تحفظ التغييرات الواردة في كائن المستخدم الممرر من خلال واجهة المستودع
  Future<void> updateUser(User user);

  /// تحذف من المستودع المستخدم الذي يطابق المعرّف الممرر إلى هذه العملية
  Future<void> deleteUser(String id);

  /// تغيّر كلمة مرور المستخدم المحدد بالمعرّف عبر عملية المستودع المخصصة لتغييرها
  Future<void> changePassword(String id, String newPassword);

  /// التحقق من صحة كلمة المرور
  Future<bool> verifyPassword(String username, String password);
}
