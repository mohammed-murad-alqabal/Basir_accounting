// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_service.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$userServiceHash() => r'ef994b40193b0091e72ba6d01d381ebf11ac63bc';

/// تنسق تحميل بيانات المستخدمين وتنفيذ عملياتهم عبر المستودع وتعرض الحالة غير المتزامنة الناتجة عنها
///
/// Copied from [UserService].
@ProviderFor(UserService)
final userServiceProvider =
    AutoDisposeAsyncNotifierProvider<UserService, List<User>>.internal(
  UserService.new,
  name: r'userServiceProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$userServiceHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$UserService = AutoDisposeAsyncNotifier<List<User>>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
