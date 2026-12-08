import 'package:basir_accounting_system/features/inventory/domain/entities/inventory_item.dart';

/// واجهة مستودع المخزون (Inventory Repository Interface)
abstract class InventoryRepository {
  /// الحصول على كل أصناف المخزون.
  Future<List<InventoryItem>> getAllItems();

  /// الحصول على صنف بواسطة المعرف.
  Future<InventoryItem?> getItemById(String id);

  /// يتيح إضافة صنف المخزون عبر واجهة المستودع، مع تمرير بيانات الصنف ككيان إلى العملية.
  Future<void> addItem(InventoryItem item);

  /// يتيح تحديث بيانات صنف المخزون عبر واجهة المستودع، باستخدام كيان الصنف الممرر إلى العملية.
  Future<void> updateItem(InventoryItem item);

  /// يتيح حذف صنف المخزون المحدد بمعرّفه عبر واجهة المستودع، ضمن عمليات إدارة الأصناف.
  Future<void> deleteItem(String id);

  /// يبحث عن أصناف المخزون باستخدام نص الاستعلام، ويعيد قائمة النتائج التي يوفرها تنفيذ المستودع.
  Future<List<InventoryItem>> searchItems(String query);

  /// الحصول على صنف بواسطة الكود (SKU/Barcode).
  Future<InventoryItem?> getItemBySku(String sku);
}
