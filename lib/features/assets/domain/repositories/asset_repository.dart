import 'package:basir_accounting_system/features/assets/domain/entities/asset_category.dart';
import 'package:basir_accounting_system/features/assets/domain/entities/fixed_asset.dart';

/// واجهة مستودع الأصول (Asset Repository Interface)
abstract class AssetRepository {
  /// يعرّف استرجاع قائمة الأصول الثابتة من خلال واجهة المستودع للجهات المستدعية.
  Future<List<FixedAsset>> getAllAssets();

  /// يعرّف استرجاع قائمة فئات الأصول من خلال واجهة المستودع للجهات المستدعية.
  Future<List<AssetCategory>> getAllCategories();

  /// يعرّف إضافة بيانات أصل ثابت إلى المستودع باستخدام كيان الأصل المقدّم.
  Future<void> addAsset(FixedAsset asset);

  /// يعرّف إضافة بيانات فئة أصل إلى المستودع باستخدام كيان الفئة المقدّم.
  Future<void> addCategory(AssetCategory category);

  /// يعرّف تحديث بيانات أصل ثابت في المستودع باستخدام كيان الأصل المقدّم.
  Future<void> updateAsset(FixedAsset asset);

  /// يعرّف تحديث بيانات فئة أصل في المستودع باستخدام كيان الفئة المقدّم.
  Future<void> updateCategory(AssetCategory category);

  /// يعرّف حذف سجل أصل ثابت من المستودع بالاستناد إلى المعرّف الممرّر.
  Future<void> deleteAsset(String id);

  /// يعرّف حذف سجل فئة أصل من المستودع بالاستناد إلى المعرّف الممرّر.
  Future<void> deleteCategory(String id);

  /// يعرّف البحث عن الأصول الثابتة في المستودع باستخدام نص الاستعلام المقدّم.
  Future<List<FixedAsset>> searchAssets(String query);
}
