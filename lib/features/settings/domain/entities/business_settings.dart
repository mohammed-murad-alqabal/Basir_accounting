import 'package:basir_accounting_system/core/models/sync_status.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'business_settings.freezed.dart';
part 'business_settings.g.dart';

/// يمثل إعدادات المنشأة وحقول الشركة والضرائب والعنوان والشعار والعملة، إلى جانب معرّف المستخدم وبيانات المزامنة والحذف.
@freezed
class BusinessSettings with _$BusinessSettings {
  /// المنشئ
  const factory BusinessSettings({
    required String id,
    required String companyName,
    String? taxNumber,
    String? address,
    String? logoUrl,
    @Default(15.0) double defaultTaxRate,
    @Default('SAR') String currencyCode,
    @Default('ر.س') String currencySymbol,

    /// معرف المستخدم لغرض عزل البيانات
    String? userId,

    /// حالة المزامنة
    @Default(SyncStatus.synced) SyncStatus syncStatus,

    /// تاريخ آخر تحديث من السيرفر
    DateTime? serverUpdatedAt,

    /// هل السجل محذوف (حذف ناعم)
    @Default(false) bool isDeleted,
  }) = _BusinessSettings;

  /// التحويل من JSON
  factory BusinessSettings.fromJson(Map<String, dynamic> json) =>
      _$BusinessSettingsFromJson(json);
}
