// ignore_for_file: lines_longer_than_80_chars
import 'package:basir_accounting_system/core/providers.dart';
import 'package:basir_accounting_system/features/accounting/application/forensic_audit_service.dart';
import 'package:basir_accounting_system/features/accounting/domain/entities/accounting_agent.dart';
import 'package:basir_accounting_system/features/accounting/domain/entities/journal_entry.dart';
import 'package:basir_accounting_system/features/accounting/domain/repositories/accounting_repository.dart';
import 'package:basir_accounting_system/features/invoices/domain/entities/invoice.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mock_data.dart';
import '../../../helpers/mock_invoice_repository.dart';

class MockAccountingRepository extends Mock implements AccountingRepository {}

void main() {
  late ForensicAuditService service;
  late MockAccountingRepository mockRepository;
  late MockInvoiceRepository mockInvoiceRepository;
  late ProviderContainer container;

  setUp(() {
    mockRepository = MockAccountingRepository();
    mockInvoiceRepository = MockInvoiceRepository();
    when(() => mockRepository.getJournalEntries()).thenAnswer((_) async => []);
    container = ProviderContainer(
      overrides: [
        accountingRepositoryProvider.overrideWithValue(mockRepository),
        invoiceRepositoryProvider.overrideWithValue(mockInvoiceRepository),
      ],
    );
    service = container.read(forensicAuditServiceProvider.notifier);
  });

  tearDown(() {
    container.dispose();
  });

  JournalEntry makeEntry({
    String id = 'je-1',
    String referenceNumber = 'JE-001',
    List<JournalEntryLine> lines = const [],
    JournalEntryStatus status = JournalEntryStatus.draft,
    String description = 'Normal transaction',
    String sourceDocument = 'manual',
    String sourceId = 'test',
    DateTime? date,
    String? hash,
    String? previousHash,
  }) {
    final now = date ?? DateTime.now();
    return JournalEntry(
      id: id,
      referenceNumber: referenceNumber,
      date: now,
      temporal: TemporalJustification(
        transactionDate: now,
        effectiveDate: now,
        recordingDate: now,
      ),
      standards: const StandardsJustification(
        standardReference: 'IFRS',
        recognitionBasis: 'Accrual',
        measurementBasis: 'Historical Cost',
      ),
      description: description,
      status: status,
      lines: lines,
      sourceDocument: sourceDocument,
      sourceId: sourceId,
      createdBy: 'test-user',
      createdAt: now,
      updatedAt: now,
      hash: hash,
      previousHash: previousHash,
      postedAt: status == JournalEntryStatus.posted ? now : null,
    );
  }

  JournalEntry makeBalancedEntry({
    String referenceNumber = 'JE-001',
    JournalEntryStatus status = JournalEntryStatus.draft,
    String description = 'Normal transaction',
    String sourceDocument = 'manual',
    String sourceId = 'test',
    DateTime? date,
    String? hash,
    String? previousHash,
  }) => makeEntry(
    referenceNumber: referenceNumber,
    status: status,
    description: description,
    sourceDocument: sourceDocument,
    sourceId: sourceId,
    date: date,
    hash: hash,
    previousHash: previousHash,
    lines: [
      JournalEntryLine(
        accountId: 'acc-debit',
        accountName: 'Cash',
        debit: Decimal.fromInt(100),
        credit: Decimal.zero,
      ),
      JournalEntryLine(
        accountId: 'acc-credit',
        accountName: 'Sales',
        debit: Decimal.zero,
        credit: Decimal.fromInt(100),
      ),
    ],
  );

  group('ForensicAuditService Process Contract', () {
    test('agent id and authority are correctly declared', () {
      expect(service.agentId, 'agent-3-forensic');
      expect(service.authority, AgentAuthority.high);
    });

    test(
      'should REJECT an unbalanced journal entry (CP-001 structural check)',
      () async {
        final entry = makeEntry(
          lines: [
            JournalEntryLine(
              accountId: 'acc-1',
              accountName: 'Cash',
              debit: Decimal.parse('1000'),
              credit: Decimal.zero,
            ),
            JournalEntryLine(
              accountId: 'acc-2',
              accountName: 'Sales',
              debit: Decimal.zero,
              credit: Decimal.parse('500'),
            ),
          ],
        );

        final result = await service.process(
          AccountingContext(
            proposedJournalEntry: entry,
            transactionType: 'manual',
          ),
        );

        expect(result.isAllowed, false);
        expect(result.rationale, 'agentRationaleForensicUnbalanced');
        expect(result.confidenceScore, 1);
      },
    );

    test(
      'should REJECT transactions with prohibited Sharia terms (CP-012)',
      () async {
        final entry = makeEntry(description: 'Interest-bearing loan payment');

        final result = await service.process(
          AccountingContext(
            proposedJournalEntry: entry,
            transactionType: 'manual',
          ),
        );

        expect(result.isAllowed, false);
        expect(result.rationale, 'agentRationaleForensicShariaViolation');
        expect(result.confidenceScore, 0.99);
      },
    );

    test('should REJECT when description contains "riba"', () async {
      final entry = makeEntry(description: 'Riba settlement adjustment');

      final result = await service.process(
        AccountingContext(
          proposedJournalEntry: entry,
          transactionType: 'manual',
        ),
      );

      expect(result.isAllowed, false);
      expect(result.rationale, 'agentRationaleForensicShariaViolation');
    });

    test('should ALLOW a high-value transaction (above 100,000 SAR) with '
        'high-value rationale (CP-009)', () async {
      final entry = makeEntry(
        lines: [
          JournalEntryLine(
            accountId: 'acc-1',
            accountName: 'Machines',
            debit: Decimal.parse('150000'),
            credit: Decimal.zero,
          ),
          JournalEntryLine(
            accountId: 'acc-2',
            accountName: 'Cash',
            debit: Decimal.zero,
            credit: Decimal.parse('150000'),
          ),
        ],
      );

      final result = await service.process(
        AccountingContext(
          proposedJournalEntry: entry,
          transactionType: 'manual',
        ),
      );

      expect(result.isAllowed, true);
      expect(result.rationale, 'agentRationaleForensicHighValue');
      expect(result.confidenceScore, 0.85);
    });

    test(
      'should ALLOW a balanced standard entry with balanced rationale',
      () async {
        final entry = makeEntry(
          date: DateTime(2026, 8, 13, 10),
          lines: [
            JournalEntryLine(
              accountId: 'acc-1',
              accountName: 'Accounts Receivable',
              debit: Decimal.parse('1150'),
              credit: Decimal.zero,
            ),
            JournalEntryLine(
              accountId: 'acc-2',
              accountName: 'Sales',
              debit: Decimal.zero,
              credit: Decimal.parse('1000'),
            ),
            JournalEntryLine(
              accountId: 'acc-3',
              accountName: 'VAT Output',
              debit: Decimal.zero,
              credit: Decimal.parse('150'),
            ),
          ],
        );

        final result = await service.process(
          AccountingContext(
            proposedJournalEntry: entry,
            transactionType: 'manual',
          ),
        );

        expect(result.isAllowed, true);
        expect(result.rationale, 'agentRationaleForensicBalanced');
        expect(result.confidenceScore, 0.95);
      },
    );
  });

  group('Forensic sequence, ledger chain, and ZATCA behavior', () {
    test(
      'reports the missing reference after the nearest prior sequence',
      () async {
        when(() => mockRepository.getJournalEntries()).thenAnswer(
          (_) async => [
            makeBalancedEntry(referenceNumber: 'JE-004'),
            makeBalancedEntry(referenceNumber: 'OTHER-900'),
            makeBalancedEntry(referenceNumber: 'JE-008'),
          ],
        );

        final result = await service.process(
          AccountingContext(
            proposedJournalEntry: makeBalancedEntry(
              referenceNumber: 'JE-010',
              date: DateTime(2026, 8, 13, 10),
            ),
            transactionType: 'manual',
          ),
        );

        expect(result.isAllowed, isTrue);
        expect(
          result.rationale,
          'Gap detected: expected JE-009 between JE-008 and JE-010.',
        );
        expect(result.confidenceScore, 0.9);
      },
    );

    test('does not report a gap for a contiguous reference sequence', () async {
      when(() => mockRepository.getJournalEntries()).thenAnswer(
        (_) async => [
          makeBalancedEntry(referenceNumber: 'JE-009'),
          makeBalancedEntry(referenceNumber: 'RCPT-002'),
        ],
      );

      final result = await service.process(
        AccountingContext(
          proposedJournalEntry: makeBalancedEntry(
            referenceNumber: 'JE-010',
            date: DateTime(2026, 8, 13, 10),
          ),
          transactionType: 'manual',
        ),
      );

      expect(result.isAllowed, isTrue);
      expect(result.rationale, 'agentRationaleForensicBalanced');
      expect(result.confidenceScore, 0.95);
    });

    test(
      'scrutinizes hash links in chronological rather than input order',
      () async {
        final earlier = makeBalancedEntry(
          date: DateTime(2026, 8),
          hash: 'previous-entry-hash',
        );
        final later = makeBalancedEntry(
          referenceNumber: 'JE-002',
          date: DateTime(2026, 8, 2),
          previousHash: 'tampered-hash',
        );
        when(
          () => mockRepository.getJournalEntries(),
        ).thenAnswer((_) async => [later, earlier]);

        final result = await service.scrutinizeHistoricalLedger();

        expect(result.isSuccess, isFalse);
        expect(result.findings, hasLength(1));
        expect(result.findings.single, contains('JE-001'));
        expect(result.findings.single, contains('JE-002'));
      },
    );

    test('accepts a valid chronological hash link', () async {
      final earlier = makeBalancedEntry(
        date: DateTime(2026, 8),
        hash: 'previous-entry-hash',
      );
      final later = makeBalancedEntry(
        referenceNumber: 'JE-002',
        date: DateTime(2026, 8, 2),
        previousHash: 'previous-entry-hash',
      );
      when(
        () => mockRepository.getJournalEntries(),
      ).thenAnswer((_) async => [later, earlier]);

      final result = await service.scrutinizeHistoricalLedger();

      expect(result.isSuccess, isTrue);
      expect(result.findings, isEmpty);
    });

    test(
      'rejects posted invoice entries with missing ZATCA identity',
      () async {
        final compliantInvoice = MockData.createTestInvoice(
          id: 'invoice-1',
        ).copyWith(zatcaUuid: 'zatca-uuid', zatcaHash: 'zatca-hash');
        final incompleteInvoices = <Invoice?>[
          null,
          compliantInvoice.copyWith(zatcaUuid: null),
          compliantInvoice.copyWith(zatcaUuid: ''),
          compliantInvoice.copyWith(zatcaHash: null),
          compliantInvoice.copyWith(zatcaHash: ''),
        ];

        for (final invoice in incompleteInvoices) {
          when(
            () => mockInvoiceRepository.getInvoiceById('invoice-1'),
          ).thenAnswer((_) async => invoice);

          final result = await service.process(
            AccountingContext(
              proposedJournalEntry: makeBalancedEntry(
                status: JournalEntryStatus.posted,
                sourceDocument: 'invoice',
                sourceId: 'invoice-1',
                date: DateTime(2026, 8, 13, 10),
              ),
              transactionType: 'invoice',
            ),
          );

          expect(result.isAllowed, isFalse);
          expect(
            result.rationale,
            'Missing ZATCA Phase 2 cryptographic identity.',
          );
          expect(result.confidenceScore, 0.99);
        }

        verify(
          () => mockInvoiceRepository.getInvoiceById('invoice-1'),
        ).called(incompleteInvoices.length);
      },
    );

    test('allows a posted invoice with both ZATCA identity fields', () async {
      final invoice = MockData.createTestInvoice(
        id: 'invoice-1',
      ).copyWith(zatcaUuid: 'zatca-uuid', zatcaHash: 'zatca-hash');
      when(
        () => mockInvoiceRepository.getInvoiceById('invoice-1'),
      ).thenAnswer((_) async => invoice);

      final result = await service.process(
        AccountingContext(
          proposedJournalEntry: makeBalancedEntry(
            status: JournalEntryStatus.posted,
            sourceDocument: 'invoice',
            sourceId: 'invoice-1',
            date: DateTime(2026, 8, 13, 10),
          ),
          transactionType: 'invoice',
        ),
      );

      expect(result.isAllowed, isTrue);
      expect(result.rationale, 'agentRationaleForensicBalanced');
      expect(result.confidenceScore, 0.95);
    });

    test(
      'does not require ZATCA identity before an invoice is posted',
      () async {
        final result = await service.process(
          AccountingContext(
            proposedJournalEntry: makeBalancedEntry(
              sourceDocument: 'invoice',
              sourceId: 'invoice-1',
              date: DateTime(2026, 8, 13, 10),
            ),
            transactionType: 'invoice',
          ),
        );

        expect(result.isAllowed, isTrue);
        expect(result.rationale, 'agentRationaleForensicBalanced');
        verifyNever(() => mockInvoiceRepository.getInvoiceById('invoice-1'));
      },
    );
  });
}
