// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ocr_service.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$ocrServiceHash() => r'162f9ccd9060134c50ac12909068b59d52ae7ab9';

/// Processes receipt images with ML Kit and returns recognized text, plus
/// any total and date the service can extract from that text.
///
/// Copied from [OcrService].
@ProviderFor(OcrService)
final ocrServiceProvider =
    AutoDisposeNotifierProvider<OcrService, void>.internal(
  OcrService.new,
  name: r'ocrServiceProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$ocrServiceHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$OcrService = AutoDisposeNotifier<void>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
