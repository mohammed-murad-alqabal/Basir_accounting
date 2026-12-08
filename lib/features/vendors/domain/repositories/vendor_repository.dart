import 'package:basir_accounting_system/features/vendors/domain/entities/vendor.dart';

/// واجهة مستودع الموردين (Vendor Repository Interface)
abstract class VendorRepository {
  /// الحصول على كل الموردين.
  Future<List<Vendor>> getAllVendors();

  /// الحصول على مورد بواسطة المعرف.
  Future<Vendor?> getVendorById(String id);

  /// يحدد هذا التصريح عملية إضافة المورد الممرر إلى قائمة الموردين
  /// التي يوفرها المستودع للتعامل معها.
  Future<void> addVendor(Vendor vendor);

  /// يحدد العقد تحديث بيانات المورد الممرر إلى المستودع لتتوافق
  /// بياناته مع الكائن المقدم إلى عملية التحديث.
  Future<void> updateVendor(Vendor vendor);

  /// يحدد العقد حذف سجل المورد الذي يطابق المعرف الممرر إلى
  /// المستودع عند تنفيذ عملية الحذف.
  Future<void> deleteVendor(String id);

  /// يحدد العقد البحث في الموردين وفق النص الممرر، ويعيد قائمة
  /// تضم النتائج التي يطابقها الاستعلام.
  Future<List<Vendor>> searchVendors(String query);
}
