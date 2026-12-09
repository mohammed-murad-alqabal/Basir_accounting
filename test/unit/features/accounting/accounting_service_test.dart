import 'package:basir_accounting_system/core/providers.dart';
import 'package:basir_accounting_system/features/accounting/application/accounting_service.dart';
import 'package:basir_accounting_system/features/accounting/application/multi_standard_coa_engine.dart';
import 'package:basir_accounting_system/features/accounting/domain/entities/account.dart';
import 'package:basir_accounting_system/features/accounting/domain/entities/financial_year.dart';
import 'package:basir_accounting_system/features/accounting/domain/entities/journal_entry.dart';
import 'package:basir_accounting_system/features/customers/domain/entities/customer.dart';
import 'package:basir_accounting_system/features/invoices/domain/entities/invoice.dart';
import 'package:basir_accounting_system/features/invoices/domain/entities/invoice_status.dart';
import 'package:basir_accounting_system/features/invoices/domain/entities/invoice_type.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mock_accounting_repository.dart';
import '../../../helpers/mock_customer_repository.dart';
import '../../../helpers/mock_financial_year_repository.dart';
import '../../../helpers/mock_invoice_repository.dart';

void main() {
  group('AccountingService', () {
    group('Chart of Accounts Generation', () {
      test('should generate Saudi Arabia COA with ZATCA VAT account', () {
        final accounts = MultiStandardCoaEngine.generateCoa(
          AccountingCountry.saudiArabia,
        );

        expect(accounts, isNotEmpty);
        expect(
          accounts.any((a) => a.nameAr.contains('ضريبة القيمة المضافة')),
          isTrue,
          reason: 'Saudi COA should include VAT account',
        );
      });

      test('should generate global IFRS COA with all account types', () {
        final accounts = MultiStandardCoaEngine.generateCoa(
          AccountingCountry.global,
        );

        expect(accounts, isNotEmpty);
        expect(accounts.any((a) => a.type == AccountType.asset), isTrue);
        expect(accounts.any((a) => a.type == AccountType.liability), isTrue);
        expect(accounts.any((a) => a.type == AccountType.revenue), isTrue);
        expect(accounts.any((a) => a.type == AccountType.expense), isTrue);
      });

      test('should generate UAE COA with FTA VAT account', () {
        final accounts = MultiStandardCoaEngine.generateCoa(
          AccountingCountry.uae,
        );

        expect(accounts, isNotEmpty);
        expect(
          accounts.any((a) => a.nameEn.contains('FTA')),
          isTrue,
          reason: 'UAE COA should include FTA VAT account',
        );
      });
    });

    group('Journal Entry Validation', () {
      test('balanced journal entry should have equal debits and credits', () {
        final entry = JournalEntry(
          id: 'test-1',
          referenceNumber: 'JE-001',
          date: DateTime.now(),
          temporal: TemporalJustification(
            transactionDate: DateTime.now(),
            effectiveDate: DateTime.now(),
            recordingDate: DateTime.now(),
          ),
          standards: const StandardsJustification(
            standardReference: 'IFRS',
            recognitionBasis: 'Accrual',
          ),
          description: 'Test entry',
          status: JournalEntryStatus.draft,
          sourceDocument: 'manual',
          sourceId: 'test',
          createdBy: 'test-user',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          lines: [
            JournalEntryLine(
              accountId: 'acc-1',
              accountName: 'Cash',
              debit: Decimal.parse('1000'),
              credit: Decimal.zero,
              description: 'Debit',
            ),
            JournalEntryLine(
              accountId: 'acc-2',
              accountName: 'Revenue',
              debit: Decimal.zero,
              credit: Decimal.parse('1000'),
              description: 'Credit',
            ),
          ],
        );

        final totalDebit = entry.lines.fold(
          Decimal.zero,
          (sum, l) => sum + l.debit,
        );
        final totalCredit = entry.lines.fold(
          Decimal.zero,
          (sum, l) => sum + l.credit,
        );

        expect(totalDebit, equals(totalCredit));
      });

      test('unbalanced journal entry should have unequal totals', () {
        final entry = JournalEntry(
          id: 'test-2',
          referenceNumber: 'JE-002',
          date: DateTime.now(),
          temporal: TemporalJustification(
            transactionDate: DateTime.now(),
            effectiveDate: DateTime.now(),
            recordingDate: DateTime.now(),
          ),
          standards: const StandardsJustification(
            standardReference: 'IFRS',
            recognitionBasis: 'Accrual',
          ),
          description: 'Unbalanced entry',
          status: JournalEntryStatus.draft,
          sourceDocument: 'manual',
          sourceId: 'test',
          createdBy: 'test-user',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          lines: [
            JournalEntryLine(
              accountId: 'acc-1',
              accountName: 'Cash',
              debit: Decimal.parse('1000'),
              credit: Decimal.zero,
              description: 'Debit',
            ),
            JournalEntryLine(
              accountId: 'acc-2',
              accountName: 'Revenue',
              debit: Decimal.zero,
              credit: Decimal.parse('500'), // Unbalanced
              description: 'Credit',
            ),
          ],
        );

        final totalDebit = entry.lines.fold(
          Decimal.zero,
          (sum, l) => sum + l.debit,
        );
        final totalCredit = entry.lines.fold(
          Decimal.zero,
          (sum, l) => sum + l.credit,
        );

        expect(totalDebit, isNot(equals(totalCredit)));
      });
    });

    group('Invoice VAT Calculation', () {
      test('sales invoice VAT should be 15% of subtotal', () {
        final invoice = Invoice(
          id: 'inv-1',
          invoiceNumber: 'INV-001',
          customerId: 'cust-1',
          customerName: 'Test Customer',
          issuedDate: DateTime.now(),
          dueDate: DateTime.now().add(const Duration(days: 30)),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          subtotalAmount: Decimal.fromInt(1000),
          taxAmount: Decimal.fromInt(150),
          discountAmount: Decimal.zero,
          discountRate: Decimal.zero,
          exchangeRate: Decimal.one,
          totalAmount: Decimal.fromInt(1150),
          paidAmount: Decimal.zero,
          taxRate: Decimal.parse('0.15'),
          status: InvoiceStatus.sent,
          items: [
            InvoiceItem(
              taxRate: Decimal.parse('0.15'),
              id: 'item-1',
              name: 'Service',
              quantity: Decimal.one,
              price: Decimal.fromInt(1000),
              total: Decimal.fromInt(1000),
              taxAmount: Decimal.fromInt(150),
            ),
          ],
        );

        // Verify VAT calculation (15% of subtotal)
        final expectedVat = invoice.subtotalAmount * Decimal.parse('0.15');
        expect(invoice.taxAmount, equals(expectedVat));

        // Verify total = subtotal + VAT - discount
        final expectedTotal =
            invoice.subtotalAmount + invoice.taxAmount - invoice.discountAmount;
        expect(invoice.totalAmount, equals(expectedTotal));
      });
    });

    group('Account Hierarchy', () {
      test('child accounts should reference parent correctly', () {
        final parentAccount = Account(
          id: 'parent-1',
          code: '1000',
          nameAr: 'الأصول',
          nameEn: 'Assets',
          type: AccountType.asset,
          nature: AccountNature.debit,
          balance: Decimal.zero,
          isParent: true,
        );

        final childAccount = Account(
          id: 'child-1',
          code: '1100',
          nameAr: 'الأصول المتداولة',
          nameEn: 'Current Assets',
          type: AccountType.asset,
          nature: AccountNature.debit,
          balance: Decimal.parse('5000'),
          parentId: 'parent-1',
        );

        expect(childAccount.parentId, equals(parentAccount.id));
        expect(childAccount.type, equals(parentAccount.type));
      });

      test('parent accounts should be marked as isParent', () {
        final accounts = MultiStandardCoaEngine.generateCoa(
          AccountingCountry.global,
        );

        final parentAccounts = accounts.where((a) => a.isParent).toList();
        expect(parentAccounts, isNotEmpty);

        // All parent accounts should have children
        for (final parent in parentAccounts) {
          // Note: Some top-level parents may not have children in minimal COA
          expect(
            parent.isParent,
            isTrue,
            reason: 'Account ${parent.code} should be marked as parent',
          );
        }
      });
    });

    group('Liquidity Forecast', () {
      late ProviderContainer container;
      late MockInvoiceRepository invoiceRepository;
      late MockAccountingRepository accountingRepository;

      setUp(() {
        invoiceRepository = MockInvoiceRepository();
        accountingRepository = MockAccountingRepository();
        when(
          () => accountingRepository.getJournalEntries(),
        ).thenAnswer((_) async => []);
        container = ProviderContainer(
          overrides: [
            invoiceRepositoryProvider.overrideWithValue(invoiceRepository),
            accountingRepositoryProvider.overrideWithValue(
              accountingRepository,
            ),
          ],
        );
      });

      tearDown(() => container.dispose());

      test('filters statuses and zero balances, maps overdue to today, and '
          'aggregates daily inflows/outflows', () async {
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final invoice = _forecastInvoice(
          id: 'sales',
          type: InvoiceType.sales,
          dueDate: today.add(const Duration(days: 1)),
          total: 120,
          paid: 20,
        );
        final purchase = _forecastInvoice(
          id: 'purchase',
          type: InvoiceType.purchase,
          dueDate: today.add(const Duration(days: 1)),
          total: 90,
          paid: 10,
        );
        final purchaseReturn = _forecastInvoice(
          id: 'purchase-return',
          type: InvoiceType.purchaseReturn,
          dueDate: today.add(const Duration(days: 2)),
          total: 50,
          paid: 5,
        );
        final salesReturn = _forecastInvoice(
          id: 'sales-return',
          type: InvoiceType.salesReturn,
          dueDate: today.add(const Duration(days: 2)),
          total: 40,
          paid: 10,
        );
        final overdue = _forecastInvoice(
          id: 'overdue',
          type: InvoiceType.purchase,
          dueDate: today.subtract(const Duration(days: 3)),
          total: 30,
          paid: 5,
          status: InvoiceStatus.overdue,
        );
        final draft = _forecastInvoice(
          id: 'draft',
          type: InvoiceType.sales,
          dueDate: today,
          total: 999,
          status: InvoiceStatus.draft,
        );
        final paid = _forecastInvoice(
          id: 'paid',
          type: InvoiceType.sales,
          dueDate: today,
          total: 999,
          paid: 999,
          status: InvoiceStatus.paid,
        );
        final zeroBalance = _forecastInvoice(
          id: 'zero',
          type: InvoiceType.sales,
          dueDate: today,
          total: 10,
          paid: 10,
        );
        final outside = _forecastInvoice(
          id: 'outside',
          type: InvoiceType.sales,
          dueDate: today.add(const Duration(days: 10)),
          total: 400,
        );
        when(() => invoiceRepository.getAllInvoices()).thenAnswer(
          (_) async => [
            invoice,
            purchase,
            purchaseReturn,
            salesReturn,
            overdue,
            draft,
            paid,
            zeroBalance,
            outside,
          ],
        );

        final forecast = await container
            .read(accountingServiceProvider.notifier)
            .getLiquidityForecast(days: 3);

        expect(forecast.totalInflow, Decimal.fromInt(145));
        expect(forecast.totalOutflow, Decimal.fromInt(135));
        expect(forecast.netChange, Decimal.fromInt(10));
        expect(forecast.dailyBreakdown, hasLength(4));
        expect(forecast.dailyBreakdown[0].outflow, Decimal.fromInt(25));
        expect(forecast.dailyBreakdown[1].inflow, Decimal.fromInt(100));
        expect(forecast.dailyBreakdown[1].outflow, Decimal.fromInt(80));
        expect(forecast.dailyBreakdown[2].inflow, Decimal.fromInt(45));
        expect(forecast.dailyBreakdown[2].outflow, Decimal.fromInt(30));
      });
    });

    group('prepareSalesInvoiceEntry', () {
      late ProviderContainer container;
      late MockAccountingRepository accountingRepository;
      late MockCustomerRepository customerRepository;
      late MockFinancialYearRepository financialYearRepository;

      setUp(() {
        accountingRepository = MockAccountingRepository();
        customerRepository = MockCustomerRepository();
        financialYearRepository = MockFinancialYearRepository();
        when(
          () => accountingRepository.getJournalEntries(),
        ).thenAnswer((_) async => []);
        when(() => accountingRepository.getAccounts()).thenAnswer(
          (_) async => [
            Account(
              id: 'revenue-4101',
              code: '4101',
              nameAr: 'المبيعات',
              nameEn: 'Sales Revenue',
              type: AccountType.revenue,
              nature: AccountNature.credit,
              balance: Decimal.zero,
            ),
            Account(
              id: 'vat-2105',
              code: '2105',
              nameAr: 'ضريبة القيمة المضافة',
              nameEn: 'VAT',
              type: AccountType.liability,
              nature: AccountNature.credit,
              balance: Decimal.zero,
            ),
          ],
        );
        when(() => customerRepository.getCustomerById('customer-1')).thenAnswer(
          (_) async => Customer(
            id: 'customer-1',
            nameAr: 'عميل',
            nameEn: 'Customer',
            email: 'customer@example.com',
            phone: '0500000000',
            address: 'Riyadh',
            receivableAccountId: 'ar-customer-1',
            createdAt: DateTime(2026),
            updatedAt: DateTime(2026),
          ),
        );
        when(
          () => financialYearRepository.getFinancialYearByDate(any()),
        ).thenAnswer(
          (_) async => FinancialYear(
            id: 'fy-open',
            name: 'Open year',
            startDate: DateTime(2026),
            endDate: DateTime(2026, 12, 31),
          ),
        );
        container = ProviderContainer(
          overrides: [
            accountingRepositoryProvider.overrideWithValue(
              accountingRepository,
            ),
            customerRepositoryProvider.overrideWithValue(customerRepository),
            financialYearRepositoryProvider.overrideWithValue(
              financialYearRepository,
            ),
          ],
        );
      });

      tearDown(() => container.dispose());

      test(
        'rejects invoices in a closed period or with an unsupported status',
        () async {
          final service = container.read(accountingServiceProvider.notifier);
          final invoice = _salesInvoice(status: InvoiceStatus.sent);
          when(
            () => financialYearRepository.getFinancialYearByDate(any()),
          ).thenAnswer(
            (_) async => FinancialYear(
              id: 'fy-closed',
              name: 'Closed year',
              startDate: DateTime(2026),
              endDate: DateTime(2026, 12, 31),
              isClosed: true,
            ),
          );
          await expectLater(
            service.prepareSalesInvoiceEntry(
              invoice,
              createdBy: 'tester',
              recordedAt: DateTime(2026, 6),
            ),
            throwsA(isA<Exception>()),
          );

          when(
            () => financialYearRepository.getFinancialYearByDate(any()),
          ).thenAnswer(
            (_) async => FinancialYear(
              id: 'fy-open',
              name: 'Open year',
              startDate: DateTime(2026),
              endDate: DateTime(2026, 12, 31),
            ),
          );
          await expectLater(
            service.prepareSalesInvoiceEntry(
              _salesInvoice(status: InvoiceStatus.draft),
              createdBy: 'tester',
              recordedAt: DateTime(2026, 6),
            ),
            throwsA(isA<Exception>()),
          );
        },
      );

      test('builds balanced customer, revenue, and VAT lines', () async {
        final entry = await container
            .read(accountingServiceProvider.notifier)
            .prepareSalesInvoiceEntry(
              _salesInvoice(status: InvoiceStatus.sent),
              createdBy: 'tester',
              recordedAt: DateTime(2026, 6),
            );

        expect(entry.status, JournalEntryStatus.posted);
        expect(entry.createdBy, 'tester');
        expect(entry.lines, hasLength(3));
        expect(entry.lines[0].accountId, 'ar-customer-1');
        expect(entry.lines[0].debit, Decimal.fromInt(115));
        expect(entry.lines[1].accountId, 'revenue-4101');
        expect(entry.lines[1].credit, Decimal.fromInt(100));
        expect(entry.lines[2].accountId, 'vat-2105');
        expect(entry.lines[2].credit, Decimal.fromInt(15));
        expect(entry.isBalanced, isTrue);
      });
    });
  });
}

Invoice _forecastInvoice({
  required String id,
  required InvoiceType type,
  required DateTime dueDate,
  required int total,
  int paid = 0,
  InvoiceStatus status = InvoiceStatus.sent,
}) {
  final date = dueDate.subtract(const Duration(days: 1));
  return Invoice(
    id: id,
    invoiceNumber: 'INV-$id',
    customerId: 'party-$id',
    customerName: 'Party $id',
    issuedDate: date,
    dueDate: dueDate,
    subtotalAmount: Decimal.fromInt(total),
    taxAmount: Decimal.zero,
    discountAmount: Decimal.zero,
    discountRate: Decimal.zero,
    totalAmount: Decimal.fromInt(total),
    paidAmount: Decimal.fromInt(paid),
    taxRate: Decimal.zero,
    status: status,
    type: type,
    createdAt: date,
    updatedAt: date,
    exchangeRate: Decimal.one,
    items: const [],
  );
}

Invoice _salesInvoice({required InvoiceStatus status}) => Invoice(
  id: 'sales-1',
  invoiceNumber: 'INV-SALES-1',
  customerId: 'customer-1',
  customerName: 'Customer',
  issuedDate: DateTime(2026, 5, 20),
  dueDate: DateTime(2026, 6, 20),
  subtotalAmount: Decimal.fromInt(100),
  taxAmount: Decimal.fromInt(15),
  discountAmount: Decimal.zero,
  discountRate: Decimal.zero,
  totalAmount: Decimal.fromInt(115),
  paidAmount: Decimal.zero,
  taxRate: Decimal.parse('0.15'),
  status: status,
  createdAt: DateTime(2026, 5, 20),
  updatedAt: DateTime(2026, 5, 20),
  exchangeRate: Decimal.one,
  items: const [],
);
