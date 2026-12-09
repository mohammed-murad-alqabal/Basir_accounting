import 'package:basir_accounting_system/features/settings/domain/entities/business_settings.dart';

/// مستودع بيانات إعدادات العمل
abstract class BusinessSettingsRepository {
  /// الحصول على الإعدادات
  Future<BusinessSettings?> getSettings();

  /// يستقبل إعدادات العمل ويحفظها من خلال واجهة المستودع، إلى جانب إمكانية طلب الإعدادات الحالية.
  Future<void> saveSettings(BusinessSettings settings);
}
