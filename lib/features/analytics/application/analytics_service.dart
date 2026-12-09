import 'dart:async';
import 'dart:convert';

import 'package:basir_accounting_system/core/providers.dart';
import 'package:basir_accounting_system/features/analytics/domain/entities/analytics_event.dart';
import 'package:isar/isar.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'analytics_service.g.dart';

/// يوفر تسجيل أحداث التحليلات المحلية والاستعلام عنها ومسحها، مع تخزينها في قاعدة Isar المستخدمة من التطبيق.
class AnalyticsService {
  /// إنشاء خدمة التحليلات
  AnalyticsService(this._isar);

  final Isar _isar;

  /// حالة تفعيل التتبع
  bool isEnabled = true;

  /// يسجل حدثاً تحليلياً محلياً عند تفعيل التتبع، مع حفظ نوعه ووقته وبياناته الإضافية بصيغة JSON.
  Future<void> logEvent(
    AnalyticsEventType type, {
    Map<String, dynamic> metadata = const {},
  }) async {
    if (!isEnabled) return;

    final metadataJson = metadata.isNotEmpty ? jsonEncode(metadata) : null;

    final event = AnalyticsEvent(
      type: type,
      timestamp: DateTime.now(),
      metadataJson: metadataJson,
    );

    await _isar.writeTxn(() async {
      await _isar.analyticsEvents.put(event);
    });
  }

  /// يعيد عدد الأحداث المخزنة التي يطابق نوعها النوع المحدد، بالاستعلام عن مجموعة أحداث Isar.
  Future<int> getEventCount(AnalyticsEventType type) async =>
      _isar.analyticsEvents.where().filter().typeEqualTo(type).count();

  /// يجلب أحدث الأحداث المحفوظة مرتبة تنازلياً حسب وقت التسجيل، ويحد النتيجة بالعدد المحدد.
  Future<List<AnalyticsEvent>> getRecentEvents({int limit = 10}) async => _isar
      .analyticsEvents
      .where()
      .sortByTimestampDesc()
      .limit(limit)
      .findAll();

  /// يمسح جميع سجلات أحداث التحليلات المخزنة في قاعدة Isar ضمن معاملة كتابة واحدة.
  Future<void> clearAllData() async {
    await _isar.writeTxn(() async {
      await _isar.analyticsEvents.clear();
    });
  }

  /// يحسب أحداث بدء الجلسة المسجلة بعد بداية اليوم الحالي، بوصفها مؤشراً لنشاط المستخدمين اليومي.
  Future<int> getDailyActiveUsersCount() async {
    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);

    return _isar.analyticsEvents
        .where()
        .filter()
        .typeEqualTo(AnalyticsEventType.sessionStart)
        .and()
        .timestampGreaterThan(startOfDay)
        .count();
  }
}

/// المزود الخاص بخدمة التحليلات
@Riverpod(keepAlive: true)
AnalyticsService? analyticsService(AnalyticsServiceRef ref) {
  final isar = ref.watch(isarProvider).value;
  if (isar == null) return null;
  return AnalyticsService(isar);
}
