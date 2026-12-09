import 'package:basir_accounting_system/core/theme/services/theme_storage_utils.dart';
import 'package:basir_accounting_system/core/theme/tokens/index.dart';
import 'package:basir_accounting_system/features/auth/presentation/providers/auth_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// تمثل حالة تخصيص الخط، بما فيها عائلة الخط المختارة
/// ومعامل تغيير حجم النص.
class FontCustomizationState {
  /// إنشاء حالة تخصيص الخطوط
  const FontCustomizationState({
    required this.fontFamily,
    required this.textScaleFactor,
  });

  /// عائلة الخط المختارة
  final String fontFamily;

  /// معامل تكبير النص
  final double textScaleFactor;

  /// ينشئ نسخة من الحالة مع استبدال القيم المحددة
  /// والإبقاء على القيم الحالية للحقول غير المحددة.
  FontCustomizationState copyWith({
    String? fontFamily,
    double? textScaleFactor,
  }) => FontCustomizationState(
    fontFamily: fontFamily ?? this.fontFamily,
    textScaleFactor: textScaleFactor ?? this.textScaleFactor,
  );
}

/// خدمة تخصيص الخطوط والأحجام
///
/// تدير حالة الخطوط والأحجام المخصصة من قبل المستخدم وتحفظها في التخزين المحلي.
/// تدعم تعدد المستخدمين عبر [basirUserProvider].
class FontCustomizationService extends AsyncNotifier<FontCustomizationState> {
  static const String _fontFamilyKey = 'custom_font_family';
  static const String _textScaleKey = 'custom_text_scale';

  @override
  Future<FontCustomizationState> build() async {
    // إعادة البناء عند تغيير المستخدم
    final user = ref.watch(basirUserProvider);
    return _loadSettings(user?.id);
  }

  /// الحصول على المفتاح المناسب للمستخدم
  String _getStorageKey(String baseKey, String? username) =>
      ThemeStorageUtils.getUserSpecificKey(baseKey, username);

  Future<FontCustomizationState> _loadSettings(String? username) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final familyKey = _getStorageKey(_fontFamilyKey, username);
      final scaleKey = _getStorageKey(_textScaleKey, username);

      final fontFamily = prefs.getString(familyKey) ?? FontFamilies.arabic;
      final textScale = prefs.getDouble(scaleKey) ?? 1.0;

      return FontCustomizationState(
        fontFamily: fontFamily,
        textScaleFactor: textScale,
      );
    } on Object catch (e) {
      debugPrint('Error loading font settings: $e');
      return const FontCustomizationState(
        fontFamily: FontFamilies.arabic,
        textScaleFactor: 1,
      );
    }
  }

  /// يحدّث عائلة الخط في الحالة الحالية ويحفظ الاختيار
  /// في التخزين المحلي الخاص بالمستخدم الحالي.
  Future<void> setFontFamily(String fontFamily) async {
    final currentState = state.value;
    if (currentState == null) return;

    state = AsyncValue.data(currentState.copyWith(fontFamily: fontFamily));
    try {
      final prefs = await SharedPreferences.getInstance();
      final user = ref.read(basirUserProvider);
      final key = _getStorageKey(_fontFamilyKey, user?.id);
      await prefs.setString(key, fontFamily);
    } on Object catch (e) {
      debugPrint('Error saving font family: $e');
    }
  }

  /// يحدّث معامل حجم النص بعد حصره بين 0.8 و1.4،
  /// ثم يحفظ القيمة ضمن تفضيلات المستخدم المحلية.
  Future<void> setTextScale(double scale) async {
    final currentState = state.value;
    if (currentState == null) return;

    // تحديد الحدود (0.8x إلى 1.4x)
    final clampedScale = scale.clamp(0.8, 1.4);

    state = AsyncValue.data(
      currentState.copyWith(textScaleFactor: clampedScale),
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      final user = ref.read(basirUserProvider);
      final key = _getStorageKey(_textScaleKey, user?.id);
      await prefs.setDouble(key, clampedScale);
    } on Object catch (e) {
      debugPrint('Error saving text scale: $e');
    }
  }

  /// يعيد عائلة الخط إلى الافتراضية ومعامل الحجم إلى واحد،
  /// ثم يحذف القيم المحفوظة للمستخدم الحالي.
  Future<void> resetToDefault() async {
    state = const AsyncValue.data(
      FontCustomizationState(
        fontFamily: FontFamilies.arabic,
        textScaleFactor: 1,
      ),
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      final user = ref.read(basirUserProvider);
      await prefs.remove(_getStorageKey(_fontFamilyKey, user?.id));
      await prefs.remove(_getStorageKey(_textScaleKey, user?.id));
    } on Object catch (e) {
      debugPrint('Error removing font settings: $e');
    }
  }
}

/// موفر خدمة تخصيص الخطوط
final fontCustomizationProvider =
    AsyncNotifierProvider<FontCustomizationService, FontCustomizationState>(
      FontCustomizationService.new,
    );
