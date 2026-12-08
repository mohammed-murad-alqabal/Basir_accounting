import 'package:basir_accounting_system/features/settings/domain/entities/barcode_config.dart';

/// مستودع إعدادات الباركود (Barcode Config Repository Interface)
abstract class BarcodeConfigRepository {
  /// الحصول على الإعدادات الحالية
  Future<BarcodeConfig> getConfig();

  /// يستقبل إعدادات الباركود ويحفظها من خلال واجهة المستودع، إلى جانب إمكانية طلب الإعدادات الحالية.
  Future<void> saveConfig(BarcodeConfig config);
}
