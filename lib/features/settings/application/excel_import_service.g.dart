// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'excel_import_service.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$excelImportServiceHash() =>
    r'fdce88c4ed591e486df93e8305626694bdcab0da';

/// خدمة استيراد البيانات من ملفات Excel إلى النظام.
///
/// Copied from [ExcelImportService].
@ProviderFor(ExcelImportService)
final excelImportServiceProvider = AutoDisposeAsyncNotifierProvider<
    ExcelImportService, List<ImportRow>>.internal(
  ExcelImportService.new,
  name: r'excelImportServiceProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$excelImportServiceHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$ExcelImportService = AutoDisposeAsyncNotifier<List<ImportRow>>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
