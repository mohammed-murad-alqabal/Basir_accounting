// ignore_for_file: avoid_redundant_argument_values, lines_longer_than_80_chars

import 'package:basir_accounting_system/core/providers.dart';
import 'package:basir_accounting_system/features/accounting/application/accounting_service.dart';
import 'package:basir_accounting_system/features/accounting/application/ledger_outbox_service.dart';
import 'package:basir_accounting_system/features/accounting/application/orchestrator_service.dart';
import 'package:basir_accounting_system/features/accounting/domain/entities/accounting_agent.dart';
import 'package:basir_accounting_system/features/accounting/domain/entities/financial_year.dart';
import 'package:basir_accounting_system/features/accounting/domain/entities/journal_entry.dart';
import 'package:basir_accounting_system/features/accounting/domain/exceptions/cognitive_exceptions.dart';
import 'package:basir_accounting_system/features/accounting/domain/repositories/accounting_repository.dart';
import 'package:basir_accounting_system/features/accounting/domain/repositories/financial_year_repository.dart';
import 'package:basir_accounting_system/features/accounting/domain/validation/journal_entry_validation_exception.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mock_accounting_repository.dart'
    show TestAuthoritativeLedgerGateway, TestLedgerPostingService;

class MockAccountingRepository extends Mock implements AccountingRepository {}

class _RejectingOrchestratorService extends OrchestratorService {
  int _callCount = 0;
  AccountingContext? _lastContext;

  @override
  Future<AgentConsensus> orchestrate(AccountingContext context) async {
    _callCount++;
    _lastContext = context;
    return AgentConsensus(
      isApproved: false,
      explanation: 'Rejected by the accounting service test.',
      agentResults: const [],
      orchestrationTimestamp: DateTime.utc(2026),
    );
  }
}

/// In-memory stub for the financial year repository.
///
/// Returns an open (never-closed) financial year that covers any
/// posting date, so `FinancialYearService.canPostToDate` resolves to
/// `true` without needing to mock the generated `AsyncNotifier`
/// provider directly (mocks cannot satisfy Riverpod's private
/// `_setElement` lifecycle call).
class InMemoryFinancialYearRepository implements FinancialYearRepository {
  @override
  Future<FinancialYear?> getCurrentFinancialYear() async {
    final years = await getAllFinancialYears();
    return years.isNotEmpty ? years.first : null;
  }

  @override
  Future<FinancialYear?> getFinancialYearByDate(DateTime date) async {
    final years = await getAllFinancialYears();
    return years.firstWhere(
      (y) => y.startDate.isBefore(date) && y.endDate.isAfter(date),
      orElse: () => years.first,
    );
  }

  @override
  Future<List<FinancialYear>> getAllFinancialYears() async {
    final now = DateTime.now();
    return [
      FinancialYear(
        id: 'fy-${now.year}',
        name: 'FY ${now.year}',
        startDate: DateTime(now.year),
        endDate: DateTime(now.year, 12, 31),
      ),
    ];
  }

  @override
  Future<void> saveFinancialYear(FinancialYear year) async {}

  @override
  Future<void> closeFinancialYear(String id, String userId) async {}

  @override
  Future<bool> isPeriodOpen(DateTime date) async => true;
}

JournalEntry _validBalancedEntry(String id) {
  final now = DateTime.now();
  return JournalEntry(
    id: id,
    referenceNumber: 'JE-$id',
    date: now,
    temporal: TemporalJustification(
      transactionDate: now,
      effectiveDate: now,
      recordingDate: now,
    ),
    standards: const StandardsJustification(
      standardReference: 'IFRS',
      recognitionBasis: 'Accrual',
    ),
    description: 'Consensus boundary test',
    status: JournalEntryStatus.draft,
    sourceDocument: 'manual',
    sourceId: id,
    createdBy: 'test-user',
    createdAt: now,
    updatedAt: now,
    lines: [
      JournalEntryLine(
        accountId: 'acc-1',
        accountName: 'Cash',
        debit: Decimal.parse('100'),
        credit: Decimal.zero,
      ),
      JournalEntryLine(
        accountId: 'acc-2',
        accountName: 'Revenue',
        debit: Decimal.zero,
        credit: Decimal.parse('100'),
      ),
    ],
  );
}

void main() {
  late MockAccountingRepository mockRepository;
  late ProviderContainer container;
  late TestLedgerPostingService testLedgerPostingService;
  late _RejectingOrchestratorService rejectingOrchestratorService;

  setUpAll(() {
    registerFallbackValue(
      JournalEntry(
        id: '',
        referenceNumber: '',
        date: DateTime.now(),
        temporal: TemporalJustification(
          transactionDate: DateTime.now(),
          effectiveDate: DateTime.now(),
          recordingDate: DateTime.now(),
        ),
        standards: const StandardsJustification(
          standardReference: '',
          recognitionBasis: '',
        ),
        description: '',
        status: JournalEntryStatus.draft,
        sourceDocument: '',
        sourceId: '',
        createdBy: '',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        lines: const [],
      ),
    );
  });

  setUp(() {
    mockRepository = MockAccountingRepository();
    testLedgerPostingService = TestLedgerPostingService(
      gateway: const TestAuthoritativeLedgerGateway(),
      repository: mockRepository,
    );
    rejectingOrchestratorService = _RejectingOrchestratorService();
    when(() => mockRepository.getJournalEntries()).thenAnswer((_) async => []);
    when(
      () => mockRepository.cacheAuthoritativeJournalEntry(any()),
    ).thenAnswer((_) async {});

    container = ProviderContainer(
      overrides: [
        accountingRepositoryProvider.overrideWithValue(mockRepository),
        ledgerPostingServiceProvider.overrideWithValue(
          testLedgerPostingService,
        ),
        orchestratorServiceProvider.overrideWith(
          () => rejectingOrchestratorService,
        ),
        financialYearRepositoryProvider.overrideWithValue(
          InMemoryFinancialYearRepository(),
        ),
      ],
    );
  });

  tearDown(() => container.dispose());

  group('AccountingService.postJournalEntry Bypass Logging', () {
    test('should record AuditLogEntry when bypassCognitive is true', () async {
      final now = DateTime.now();
      final entry = JournalEntry(
        id: 'test-bypass',
        referenceNumber: 'JE-BYPASS',
        date: now,
        temporal: TemporalJustification(
          transactionDate: now,
          effectiveDate: now,
          recordingDate: now,
        ),
        standards: const StandardsJustification(
          standardReference: 'IFRS',
          recognitionBasis: 'Accrual',
        ),
        description: 'Bypass test',
        status: JournalEntryStatus.draft,
        sourceDocument: 'manual',
        sourceId: 'test',
        createdBy: 'test-user',
        createdAt: now,
        updatedAt: now,
        lines: [
          JournalEntryLine(
            accountId: 'acc-1',
            accountName: 'Cash',
            debit: Decimal.parse('100'),
            credit: Decimal.zero,
            description: 'D',
          ),
          JournalEntryLine(
            accountId: 'acc-2',
            accountName: 'Exp',
            debit: Decimal.zero,
            credit: Decimal.parse('100'),
            description: 'C',
          ),
        ],
      );

      final service = container.read(accountingServiceProvider.notifier);

      await service.postJournalEntry(entry, bypassCognitive: true);

      // Verify the authoritative posting port received the audited entry.
      final capturedEntry = testLedgerPostingService.postedEntries.single;

      expect(capturedEntry.auditLogs, isNotEmpty);
      expect(capturedEntry.auditLogs.first.action, equals('COGNITIVE_BYPASS'));
      expect(capturedEntry.auditLogs.first.actor, equals('system'));
      expect(
        capturedEntry.auditLogs.first.rationale,
        contains('Consensus bypassed'),
      );
      verifyNever(() => mockRepository.addJournalEntry(any()));
    });

    test('requires approved consensus before posting by default', () async {
      final entry = _validBalancedEntry('test-consensus-required');
      final service = container.read(accountingServiceProvider.notifier);

      await expectLater(
        service.postJournalEntry(entry),
        throwsA(isA<CognitiveConsensusException>()),
      );

      expect(rejectingOrchestratorService._callCount, 1);
      expect(
        rejectingOrchestratorService._lastContext?.proposedJournalEntry,
        same(entry),
      );
      expect(
        rejectingOrchestratorService._lastContext?.transactionType,
        entry.sourceDocument,
      );
      expect(testLedgerPostingService.postedEntries, isEmpty);
      verifyNever(() => mockRepository.addJournalEntry(any()));
    });

    test('rejects an invalid entry before repository persistence', () async {
      final now = DateTime.now();
      final entry = JournalEntry(
        id: 'test-invalid-boundary',
        referenceNumber: 'JE-INVALID',
        date: now,
        temporal: TemporalJustification(
          transactionDate: now,
          effectiveDate: now,
          recordingDate: now,
        ),
        standards: const StandardsJustification(
          standardReference: 'IFRS',
          recognitionBasis: 'Accrual',
        ),
        description: 'Invalid entry boundary test',
        status: JournalEntryStatus.draft,
        sourceDocument: 'manual',
        sourceId: 'test',
        createdBy: 'test-user',
        createdAt: now,
        updatedAt: now,
        lines: [
          JournalEntryLine(
            accountId: 'acc-1',
            accountName: 'Cash',
            debit: Decimal.parse('100'),
            credit: Decimal.parse('100'),
          ),
          JournalEntryLine(
            accountId: 'acc-2',
            accountName: 'Revenue',
            debit: Decimal.zero,
            credit: Decimal.parse('100'),
          ),
        ],
      );
      final service = container.read(accountingServiceProvider.notifier);

      await expectLater(
        service.postJournalEntry(entry, bypassCognitive: true),
        throwsA(isA<JournalEntryValidationException>()),
      );
      expect(testLedgerPostingService.postedEntries, isEmpty);
      verifyNever(() => mockRepository.addJournalEntry(any()));
    });
  });
}
