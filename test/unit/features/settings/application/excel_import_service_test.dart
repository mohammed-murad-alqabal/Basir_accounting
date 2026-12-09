import 'dart:io';

import 'package:basir_accounting_system/core/providers.dart';
import 'package:basir_accounting_system/features/accounting/domain/entities/account.dart';
import 'package:basir_accounting_system/features/accounting/domain/entities/journal_entry.dart';
import 'package:basir_accounting_system/features/accounting/domain/repositories/accounting_repository.dart';
import 'package:basir_accounting_system/features/customers/domain/entities/customer.dart';
import 'package:basir_accounting_system/features/customers/domain/repositories/customer_repository.dart';
import 'package:basir_accounting_system/features/forensics/application/ledger_integrity_service.dart';
import 'package:basir_accounting_system/features/settings/application/excel_import_service.dart';
import 'package:basir_accounting_system/features/settings/domain/entities/import_row.dart';
import 'package:decimal/decimal.dart';
import 'package:excel/excel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockCustomerRepository extends Mock implements CustomerRepository {}

class _MockAccountingRepository extends Mock implements AccountingRepository {}

class _FakeCustomer extends Fake implements Customer {}

class _FakeAccount extends Fake implements Account {}

class _FakeJournalEntry extends Fake implements JournalEntry {}

class _TestLedgerIntegrityService extends LedgerIntegrityService {
  _TestLedgerIntegrityService(super._ref);

  int verificationCount = 0;

  @override
  Future<void> verifyLedger() async {
    verificationCount++;
  }
}

void main() {
  late ProviderContainer container;
  late _MockCustomerRepository customerRepository;
  late _MockAccountingRepository accountingRepository;
  late _TestLedgerIntegrityService integrityService;

  setUpAll(() {
    registerFallbackValue(_FakeCustomer());
    registerFallbackValue(_FakeAccount());
    registerFallbackValue(_FakeJournalEntry());
  });

  setUp(() {
    customerRepository = _MockCustomerRepository();
    accountingRepository = _MockAccountingRepository();

    when(() => customerRepository.addCustomer(any())).thenAnswer((_) async {});
    when(() => accountingRepository.addAccount(any())).thenAnswer((_) async {});
    when(
      () => accountingRepository.getJournalEntries(),
    ).thenAnswer((_) async => []);
    when(
      () => accountingRepository.addJournalEntry(any()),
    ).thenAnswer((_) async {});

    container = ProviderContainer(
      overrides: [
        customerRepositoryProvider.overrideWithValue(customerRepository),
        accountingRepositoryProvider.overrideWithValue(accountingRepository),
        ledgerIntegrityServiceProvider.overrideWith(
          (ref) => integrityService = _TestLedgerIntegrityService(ref),
        ),
      ],
    );
  });

  tearDown(() => container.dispose());

  group('ExcelImportService', () {
    test(
      'parses debit and credit rows, skips blank rows, and flags an invalid balance',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'excel-import-',
        );
        addTearDown(() => directory.delete(recursive: true));
        final file = File('${directory.path}/customers.xlsx');
        final workbook = Excel.createExcel();
        final sheet = workbook['Sheet1'];
        sheet.appendRow([
          TextCellValue('Name'),
          TextCellValue('Phone'),
          TextCellValue('Address'),
          TextCellValue('Balance'),
          TextCellValue('Nature'),
        ]);
        sheet.appendRow([
          TextCellValue('Debit customer'),
          TextCellValue('0500000001'),
          TextCellValue('Riyadh'),
          TextCellValue('125.50'),
          TextCellValue('Debit'),
        ]);
        sheet.appendRow([
          TextCellValue('Credit customer'),
          TextCellValue('0500000002'),
          TextCellValue('Jeddah'),
          TextCellValue('40'),
          TextCellValue('Credit'),
        ]);
        sheet.appendRow([
          TextCellValue('Zero balance customer'),
          null,
          null,
          TextCellValue(''),
          TextCellValue('Debit'),
        ]);
        sheet.appendRow([TextCellValue(''), null, null, null, null]);
        sheet.appendRow([
          TextCellValue('Invalid balance'),
          null,
          null,
          TextCellValue('not-a-number'),
          TextCellValue('Debit'),
        ]);
        await file.writeAsBytes(workbook.encode()!);

        await container
            .read(excelImportServiceProvider.notifier)
            .pickAndParse(picker: () async => [file.path]);

        final rows = container.read(excelImportServiceProvider).valueOrNull!;
        expect(rows, hasLength(4));
        expect(rows[0].nature, AccountNature.debit);
        expect(rows[0].balance, Decimal.parse('125.50'));
        expect(rows[1].nature, AccountNature.credit);
        expect(rows[1].balance, Decimal.fromInt(40));
        expect(rows[2].name, 'Zero balance customer');
        expect(rows[2].balance, Decimal.zero);
        expect(rows[2].isValid, isTrue);
        expect(rows[3].name, 'Invalid balance');
        expect(rows[3].balance, Decimal.zero);
        expect(rows[3].isValid, isFalse);
        expect(rows[3].error, contains('not-a-number'));
      },
    );

    test(
      'returns an empty list when the user cancels file selection',
      () async {
        await container
            .read(excelImportServiceProvider.notifier)
            .pickAndParse(picker: () async => []);

        expect(container.read(excelImportServiceProvider).valueOrNull, isEmpty);
      },
    );

    test('returns an empty list when the selected file path is null', () async {
      await container
          .read(excelImportServiceProvider.notifier)
          .pickAndParse(picker: () async => [null]);

      expect(container.read(excelImportServiceProvider).valueOrNull, isEmpty);
    });

    test('exposes a file picker exception as an error state', () async {
      await container
          .read(excelImportServiceProvider.notifier)
          .pickAndParse(
            picker: () async => throw Exception('file selection failed'),
          );

      final state = container.read(excelImportServiceProvider);
      expect(state.hasError, isTrue);
      expect(state.error.toString(), contains('file selection failed'));
    });

    test('does not write or verify when the import contains no rows', () async {
      final subscription = container.listen(
        excelImportServiceProvider,
        (previous, next) {},
      );
      addTearDown(subscription.close);
      await container.read(excelImportServiceProvider.future);
      final service = container.read(excelImportServiceProvider.notifier);
      await service.pickAndParse(picker: () async => []);
      integrityService =
          container.read(ledgerIntegrityServiceProvider.notifier)
              as _TestLedgerIntegrityService;

      await service.commitImport();

      verifyNever(() => customerRepository.addCustomer(any()));
      verifyNever(() => accountingRepository.addAccount(any()));
      verifyNever(() => accountingRepository.addJournalEntry(any()));
      expect(integrityService.verificationCount, 0);
      expect(container.read(excelImportServiceProvider).valueOrNull, isEmpty);
    });

    test(
      'commits only valid rows and awaits customer, account, and entry writes in order',
      () async {
        final operations = <String>[];
        when(() => customerRepository.addCustomer(any())).thenAnswer((_) async {
          operations.add('customer:start');
          await Future<void>.delayed(Duration.zero);
          operations.add('customer:done');
        });
        when(() => accountingRepository.addAccount(any())).thenAnswer((
          _,
        ) async {
          operations.add('account:start');
          await Future<void>.delayed(Duration.zero);
          operations.add('account:done');
        });
        when(() => accountingRepository.addJournalEntry(any())).thenAnswer((
          _,
        ) async {
          operations.add('entry:start');
          await Future<void>.delayed(Duration.zero);
          operations.add('entry:done');
        });

        final subscription = container.listen(
          excelImportServiceProvider,
          (previous, next) {},
        );
        addTearDown(subscription.close);
        await container.read(excelImportServiceProvider.future);
        final service = container.read(excelImportServiceProvider.notifier);
        await service.commitImport(
          rowsToCommit: [
            ImportRow(
              name: 'Creditor',
              phone: '0501234567',
              address: 'Riyadh',
              balance: Decimal.fromInt(75),
              nature: AccountNature.credit,
            ),
            ImportRow(
              name: 'Invalid row',
              balance: Decimal.fromInt(20),
              nature: AccountNature.debit,
              error: 'invalid source row',
            ),
          ],
        );

        final customer =
            verify(
                  () => customerRepository.addCustomer(captureAny()),
                ).captured.single
                as Customer;
        final account =
            verify(
                  () => accountingRepository.addAccount(captureAny()),
                ).captured.single
                as Account;
        final entry =
            verify(
                  () => accountingRepository.addJournalEntry(captureAny()),
                ).captured.single
                as JournalEntry;

        expect(customer.nameEn, 'Creditor');
        expect(customer.receivableAccountId, account.id);
        expect(account.balance, Decimal.fromInt(75));
        expect(entry.lines, hasLength(2));
        expect(entry.lines.first.credit, Decimal.fromInt(75));
        expect(entry.lines.last.debit, Decimal.fromInt(75));
        expect(entry.hash, isNotEmpty);
        expect(operations, [
          'customer:start',
          'customer:done',
          'account:start',
          'account:done',
          'entry:start',
          'entry:done',
        ]);
        expect(integrityService.verificationCount, 1);
        expect(container.read(excelImportServiceProvider).valueOrNull, isEmpty);
      },
    );

    test('exposes a repository failure as an error state', () async {
      when(
        () => accountingRepository.addAccount(any()),
      ).thenThrow(Exception('account persistence failed'));
      final subscription = container.listen(
        excelImportServiceProvider,
        (previous, next) {},
      );
      addTearDown(subscription.close);
      await container.read(excelImportServiceProvider.future);
      final service = container.read(excelImportServiceProvider.notifier);
      await service.commitImport(
        rowsToCommit: [
          ImportRow(
            name: 'Customer',
            balance: Decimal.fromInt(30),
            nature: AccountNature.debit,
          ),
        ],
      );

      final state = container.read(excelImportServiceProvider);
      expect(state.hasError, isTrue);
      expect(state.error.toString(), contains('account persistence failed'));
      verify(() => customerRepository.addCustomer(any())).called(1);
      verify(() => accountingRepository.addAccount(any())).called(1);
      verifyNever(() => accountingRepository.addJournalEntry(any()));
    });
  });
}
