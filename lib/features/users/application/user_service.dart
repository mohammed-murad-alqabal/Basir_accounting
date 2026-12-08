import 'package:basir_accounting_system/core/providers.dart';
import 'package:basir_accounting_system/features/users/domain/entities/user.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'user_service.g.dart';

/// تنسق تحميل بيانات المستخدمين وتنفيذ عملياتهم عبر المستودع وتعرض الحالة غير المتزامنة الناتجة عنها
@riverpod
class UserService extends _$UserService {
  @override
  FutureOr<List<User>> build() async {
    final repo = ref.watch(userRepositoryProvider);
    return repo.getAllUsers();
  }

  /// تنشئ مستخدماً عبر المستودع وتحوّل الحالة إلى التحميل ثم تسجل الخطأ في الحالة إذا فشلت عملية الإنشاء
  Future<void> createUser(User user, String password) async {
    state = const AsyncValue.loading();
    try {
      final repo = ref.read(userRepositoryProvider);
      await repo.createUser(user, password);
      ref.invalidateSelf();
    } on Exception catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  /// تحدّث بيانات المستخدم الممرر عبر المستودع ثم تبطل حالة الخدمة بعد اكتمال عملية التحديث
  Future<void> updateUser(User user) async {
    try {
      final repo = ref.read(userRepositoryProvider);
      await repo.updateUser(user);
      ref.invalidateSelf();
    } on Exception {
      rethrow;
    }
  }

  /// تحذف المستخدم المحدد بالمعرّف الممرر عبر المستودع ثم تبطل حالة الخدمة بعد اكتمال عملية الحذف
  Future<void> deleteUser(String id) async {
    try {
      final repo = ref.read(userRepositoryProvider);
      await repo.deleteUser(id);
      ref.invalidateSelf();
    } on Exception {
      rethrow;
    }
  }

  /// تغيّر كلمة مرور المستخدم المحدد بالمعرّف عبر تمرير كلمة المرور الجديدة إلى المستودع
  Future<void> changePassword(String id, String newPassword) async {
    try {
      final repo = ref.read(userRepositoryProvider);
      await repo.changePassword(id, newPassword);
    } on Exception {
      rethrow;
    }
  }
}
