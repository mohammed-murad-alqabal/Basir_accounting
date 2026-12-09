import 'package:basir_accounting_system/core/constants.dart';
import 'package:basir_accounting_system/features/mfa/domain/services/local_auth_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:mocktail/mocktail.dart';

class _MockSecureStorage extends Mock implements FlutterSecureStorage {}

class _MockLocalAuthentication extends Mock implements LocalAuthentication {}

void main() {
  late _MockSecureStorage secureStorage;
  late _MockLocalAuthentication localAuth;
  late LocalAuthService service;
  late Map<String, String> storedValues;
  late List<BiometricType> availableBiometrics;
  var authenticationResult = true;

  setUp(() {
    secureStorage = _MockSecureStorage();
    localAuth = _MockLocalAuthentication();
    storedValues = <String, String>{};
    availableBiometrics = <BiometricType>[];
    authenticationResult = true;

    when(() => secureStorage.read(key: any(named: 'key'))).thenAnswer(
      (invocation) async =>
          storedValues[invocation.namedArguments[#key] as String],
    );
    when(
      () => secureStorage.write(
        key: any(named: 'key'),
        value: any(named: 'value'),
      ),
    ).thenAnswer((invocation) async {
      final key = invocation.namedArguments[#key] as String;
      final value = invocation.namedArguments[#value] as String?;
      if (value == null) {
        storedValues.remove(key);
      } else {
        storedValues[key] = value;
      }
    });
    when(() => secureStorage.delete(key: any(named: 'key'))).thenAnswer((
      invocation,
    ) async {
      storedValues.remove(invocation.namedArguments[#key] as String);
    });
    when(
      () => localAuth.getAvailableBiometrics(),
    ).thenAnswer((_) async => availableBiometrics);
    when(
      () => localAuth.authenticate(
        localizedReason: any(named: 'localizedReason'),
      ),
    ).thenAnswer((_) async => authenticationResult);

    service = LocalAuthService(
      secureStorage: secureStorage,
      localAuth: localAuth,
    );
  });

  tearDown(() => service.dispose());

  test('creates the default local authentication adapter when omitted', () {
    final defaultService = LocalAuthService(secureStorage: secureStorage);
    addTearDown(defaultService.dispose);

    expect(defaultService, isA<LocalAuthService>());
  });

  group('PIN', () {
    test(
      'stores a salted hash, verifies it, and removes both values',
      () async {
        expect(await service.hasPinCode(), isFalse);

        await service.setPinCode('482951');

        final hash = storedValues[StorageKeys.pinCode];
        final salt = storedValues[StorageKeys.pinSalt];
        expect(hash, isNotNull);
        expect(hash, isNot('482951'));
        expect(hash, hasLength(64));
        expect(salt, isNotNull);
        expect(await service.hasPinCode(), isTrue);
        expect(await service.verifyPinCode('482951'), isTrue);
        expect(await service.verifyPinCode('482950'), isFalse);

        await service.clearPinCode();

        expect(await service.hasPinCode(), isFalse);
        expect(storedValues, isNot(contains(StorageKeys.pinCode)));
        expect(storedValues, isNot(contains(StorageKeys.pinSalt)));
        expect(await service.verifyPinCode('482951'), isFalse);
      },
    );

    test('returns false when the hash or salt is missing', () async {
      storedValues[StorageKeys.pinCode] = 'some-hash';
      expect(await service.verifyPinCode('1234'), isFalse);

      storedValues
        ..remove(StorageKeys.pinCode)
        ..[StorageKeys.pinSalt] = 'some-salt';
      expect(await service.verifyPinCode('1234'), isFalse);
    });
  });

  group('pattern lock', () {
    const pattern = <int>[1, 2, 3, 6];

    test('stores, verifies, and clears a salted pattern', () async {
      expect(await service.hasPatternLock(), isFalse);
      storedValues[StorageKeys.patternString] = 'stale-plaintext-pattern';

      await service.setPatternLock(pattern);

      expect(storedValues[StorageKeys.patternHash], isNotNull);
      expect(storedValues[StorageKeys.patternSalt], isNotNull);
      expect(storedValues, isNot(contains(StorageKeys.patternString)));
      expect(await service.hasPatternLock(), isTrue);
      expect(await service.verifyPatternLock(pattern), isTrue);
      expect(await service.verifyPatternLock(<int>[1, 2, 3, 5]), isFalse);

      await service.clearPatternLock();

      expect(await service.hasPatternLock(), isFalse);
      expect(storedValues, isNot(contains(StorageKeys.patternHash)));
      expect(storedValues, isNot(contains(StorageKeys.patternSalt)));
      expect(storedValues, isNot(contains(StorageKeys.patternLock)));
      expect(storedValues, isNot(contains(StorageKeys.patternString)));
    });

    test('migrates a matching legacy pattern to salted storage', () async {
      storedValues[StorageKeys.patternLock] = '1-2-3-6';

      expect(await service.verifyPatternLock(pattern), isTrue);

      expect(storedValues[StorageKeys.patternHash], isNotNull);
      expect(storedValues[StorageKeys.patternSalt], isNotNull);
      expect(storedValues, isNot(contains(StorageKeys.patternString)));
      expect(storedValues, isNot(contains(StorageKeys.patternLock)));
      expect(await service.verifyPatternLock(pattern), isTrue);
    });

    test('removes a previously stored plaintext pattern', () async {
      storedValues[StorageKeys.patternHash] = 'salted-hash';
      storedValues[StorageKeys.patternSalt] = 'salt';
      storedValues[StorageKeys.patternString] = '1-2-3-6';

      expect(await service.hasPatternLock(), isTrue);
      expect(storedValues, isNot(contains(StorageKeys.patternString)));
    });

    test(
      'rejects a wrong or malformed legacy pattern without migration',
      () async {
        storedValues[StorageKeys.patternLock] = '1-2-3-5';
        expect(await service.verifyPatternLock(pattern), isFalse);
        expect(storedValues[StorageKeys.patternLock], '1-2-3-5');

        storedValues[StorageKeys.patternLock] = 'not-a-pattern';
        expect(await service.verifyPatternLock(pattern), isFalse);
        expect(storedValues[StorageKeys.patternLock], 'not-a-pattern');
      },
    );

    test(
      'returns false when neither current nor legacy pattern exists',
      () async {
        expect(await service.verifyPatternLock(pattern), isFalse);
      },
    );
  });

  group('MFA flags', () {
    test(
      'reads false defaults and persists app, resume, cloud, and biometric flags',
      () async {
        expect(await service.isAppLockEnabled(), isFalse);
        expect(await service.isLockOnResume(), isFalse);
        expect(await service.isCloudMfaRequired(), isFalse);
        expect(await service.isBiometricEnabled(), isFalse);

        await service.setAppLockEnabled(enabled: true);
        await service.setLockOnResume(enabled: true);
        await service.setCloudMfaRequired(enabled: true);
        await service.setBiometricEnabled(enabled: true);

        expect(await service.isAppLockEnabled(), isTrue);
        expect(await service.isLockOnResume(), isTrue);
        expect(await service.isCloudMfaRequired(), isTrue);
        expect(await service.isBiometricEnabled(), isTrue);

        await service.setAppLockEnabled(enabled: false);
        await service.setLockOnResume(enabled: false);
        await service.setCloudMfaRequired(enabled: false);
        await service.setBiometricEnabled(enabled: false);

        expect(await service.isAppLockEnabled(), isFalse);
        expect(await service.isLockOnResume(), isFalse);
        expect(await service.isCloudMfaRequired(), isFalse);
        expect(await service.isBiometricEnabled(), isFalse);
      },
    );
  });

  group('last unlock', () {
    test('records and reads the persisted unlock timestamp exactly', () async {
      await service.recordMfaUnlock();

      final timestamp = storedValues[StorageKeys.mfaLastUnlockAtMs];
      final lastUnlock = await service.getLastMfaUnlockAt();
      expect(timestamp, isNotNull);
      expect(lastUnlock, isNotNull);
      expect(
        lastUnlock,
        DateTime.fromMillisecondsSinceEpoch(int.parse(timestamp!)),
      );
    });

    test('returns null when the timestamp is missing or malformed', () async {
      expect(await service.getLastMfaUnlockAt(), isNull);
      storedValues[StorageKeys.mfaLastUnlockAtMs] = 'not-a-timestamp';
      expect(await service.getLastMfaUnlockAt(), isNull);
    });
  });

  group('login', () {
    test('publishes the username after a successful PIN login only', () async {
      storedValues[StorageKeys.username] = 'accountant';
      await service.setPinCode('1234');
      final authState = expectLater(
        service.onAuthStateChange,
        emits('accountant'),
      );

      expect(await service.loginWithPin('1234'), isTrue);
      await authState;
      expect(await service.loginWithPin('4321'), isFalse);
    });

    test('publishes the username after a successful pattern login', () async {
      storedValues[StorageKeys.username] = 'accountant';
      await service.setPatternLock(<int>[0, 1, 4, 7]);
      final authState = expectLater(
        service.onAuthStateChange,
        emits('accountant'),
      );

      expect(await service.loginWithPattern(<int>[0, 1, 4, 7]), isTrue);
      await authState;
      expect(await service.loginWithPattern(<int>[0, 1, 4, 8]), isFalse);
    });

    test(
      'requires biometric login to be enabled and publishes username on success',
      () async {
        expect(await service.loginWithBiometric(), isFalse);

        await service.setBiometricEnabled(enabled: true);
        storedValues[StorageKeys.username] = 'accountant';
        final authState = expectLater(
          service.onAuthStateChange,
          emits('accountant'),
        );

        expect(await service.loginWithBiometric(), isTrue);
        await authState;
      },
    );

    test('returns false when biometric authentication is declined', () async {
      await service.setBiometricEnabled(enabled: true);
      authenticationResult = false;

      expect(await service.loginWithBiometric(), isFalse);
    });
  });

  group('biometric availability and failures', () {
    test('reports availability for supported biometric types', () async {
      for (final type in BiometricType.values) {
        availableBiometrics = <BiometricType>[type];
        expect(await service.canCheckBiometric(), isTrue);
      }
    });

    test('returns false when no biometric is enrolled', () async {
      availableBiometrics = <BiometricType>[];
      expect(await service.canCheckBiometric(), isFalse);
    });

    test(
      'returns false when checking availability throws a platform error',
      () async {
        when(
          () => localAuth.getAvailableBiometrics(),
        ).thenThrow(PlatformException(code: 'biometric_unavailable'));

        expect(await service.canCheckBiometric(), isFalse);
      },
    );

    test(
      'returns false when checking availability throws another exception',
      () async {
        when(
          () => localAuth.getAvailableBiometrics(),
        ).thenThrow(Exception('device unavailable'));

        expect(await service.canCheckBiometric(), isFalse);
      },
    );

    test('returns false when biometric authentication throws', () async {
      when(
        () => localAuth.authenticate(
          localizedReason: any(named: 'localizedReason'),
        ),
      ).thenThrow(PlatformException(code: 'authentication_failed'));

      expect(await service.authenticateWithBiometric(), isFalse);
    });
  });
}
