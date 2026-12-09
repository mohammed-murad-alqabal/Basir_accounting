import 'package:basir_accounting_system/features/inventory/domain/entities/warehouse.dart';

/// واجهة مستودع المستودعات
abstract class WarehouseRepository {
  /// يجلب قائمة بجميع كيانات المستودعات عبر واجهة المستودع، لتكون متاحة لعمليات طبقة التطبيق.
  Future<List<Warehouse>> getAllWarehouses();

  /// جلب مستودع محدد بالمعرف
  Future<Warehouse?> getWarehouseById(String id);

  /// يتيح إضافة مستودع عبر واجهة المستودع، بتمرير بياناته إلى العملية ضمن كيان المستودع.
  Future<void> addWarehouse(Warehouse warehouse);

  /// يتيح تحديث بيانات مستودع عبر واجهة المستودع، بتمرير كيان المستودع المطلوب تحديثه إلى العملية.
  Future<void> updateWarehouse(Warehouse warehouse);

  /// يتيح حذف المستودع المحدد بمعرّفه عبر واجهة المستودع، ضمن عمليات إدارة بيانات المستودعات.
  Future<void> deleteWarehouse(String id);
}
