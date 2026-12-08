/// اختبارات السلوك المرئي لنموذج القيد اليدوي.
library;

import 'dart:async';

import 'package:basir_accounting_system/core/providers.dart';
import 'package:basir_accounting_system/core/theme/tokens/app_icons.dart';
import 'package:basir_accounting_system/features/accounting/application/accounting_service.dart';
import 'package:basir_accounting_system/features/accounting/application/orchestrator_service.dart';
import 'package:basir_accounting_system/features/accounting/domain/entities/account.dart';
import 'package:basir_accounting_system/features/accounting/domain/entities/accounting_agent.dart';
import 'package:basir_accounting_system/features/accounting/domain/entities/journal_entry.dart';
import 'package:basir_accounting_system/features/accounting/presentation/screens/journal_entry_form_screen.dart';
import 'package:basir_accounting_system/l10n/app_localizations.dart';
import 'package:basir_accounting_system/shared/widgets/app_enhanced_button.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAccountingService extends AccountingService {
  _FakeAccountingService(this.accounts);

  final List<Account> accounts;
  final List<JournalEntry> postedEntries = [];
  final List<JournalEntry> draftEntries = [];
  final List<bool> bypassCognitiveFlags = [];

  @override
  FutureOr<List<JournalEntry>> build() => const [];

  @override
  Future<List<Account>> getAccounts() async => accounts;

  @override
  Future<void> postJournalEntry(
    JournalEntry entry, {
    bool bypassCognitive = false,
  }) async {
    postedEntries.add(entry);
    bypassCognitiveFlags.add(bypassCognitive);
  }

  @override
  Future<void> saveJournalEntryDraft(JournalEntry entry) async {
    draftEntries.add(entry);
  }
}

class _ApprovedOrchestratorService extends OrchestratorService {
  @override
  FutureOr<void> build() {}

  @override
  Future<AgentConsensus> orchestrate(AccountingContext context) async =>
      AgentConsensus(
        isApproved: true,
        explanation: 'Approved accounting entry for test',
        agentResults: const [
          AgentResult(
            agentId: 'Forensic Audit',
            isAllowed: true,
            rationale: 'agentRationaleForensicBalanced',
            confidenceScore: 0.99,
          ),
        ],
        orchestrationTimestamp: DateTime(2026),
      );
}

Account _leafAccount({
  required String id,
  required String code,
  required String nameAr,
}) => Account(
  id: id,
  code: code,
  nameAr: nameAr,
  nameEn: nameAr,
  type: AccountType.asset,
  nature: AccountNature.debit,
  balance: Decimal.zero,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppLocalizations l10n;

  setUpAll(() async {
    l10n = await AppLocalizations.delegate.load(const Locale('ar'));
  });

  late _FakeAccountingService accountingService;
  late ProviderContainer container;

  setUp(() {
    accountingService = _FakeAccountingService([
      _leafAccount(id: 'cash', code: '1100', nameAr: 'النقدية'),
      _leafAccount(id: 'sales', code: '4100', nameAr: 'المبيعات'),
    ]);
    container = ProviderContainer(
      overrides: [
        accountingServiceProvider.overrideWith(() => accountingService),
        orchestratorServiceProvider.overrideWith(
          _ApprovedOrchestratorService.new,
        ),
        appIconsProvider.overrideWithValue(const MaterialAppIcons()),
        basirUserProvider.overrideWith((ref) => null),
      ],
    );
  });

  tearDown(() => container.dispose());

  Widget testApp() => UncontrolledProviderScope(
    container: container,
    child: const MaterialApp(
      locale: Locale('ar'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: JournalEntryFormScreen(),
    ),
  );

  testWidgets('يعرض سطرين ابتدائيين وحالة عدم توازن قبل الإدخال', (
    tester,
  ) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    expect(find.byType(DropdownButtonFormField<String>), findsNWidgets(2));
    expect(find.text(l10n.labelUnbalanced), findsOneWidget);
    expect(find.text(l10n.labelDebit), findsNWidgets(3));
    expect(find.text(l10n.labelCredit), findsNWidgets(3));
  });

  testWidgets('يضيف سطر قيد جديد عند الضغط على زر الإضافة', (tester) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byType(IconButton).first);
    await tester.pumpAndSettle();

    expect(find.byType(DropdownButtonFormField<String>), findsNWidgets(3));
  });

  testWidgets('يحدّث ملخص التوازن عند إدخال مدين ودائن متساويين', (
    tester,
  ) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    final amountFields = find.byType(TextFormField);
    await tester.enterText(amountFields.at(4), '125');
    await tester.pump();
    expect(find.text(l10n.labelUnbalanced), findsOneWidget);
    expect(find.text('${l10n.labelDiff}: 125'), findsOneWidget);

    await tester.enterText(amountFields.at(7), '125');
    await tester.pump();

    expect(find.text(l10n.labelBalanced), findsOneWidget);
    expect(find.text('${l10n.labelDiff}: 125'), findsNothing);
  });

  testWidgets('يعرض حقول المبلغ وسعر الصرف بعد اختيار عملة أجنبية', (
    tester,
  ) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    final addCurrency = find.text(l10n.labelAddCurrency).first;
    await tester.ensureVisible(addCurrency);
    await tester.tap(addCurrency);
    await tester.pumpAndSettle();
    await tester.tap(find.text('USD'));
    await tester.pumpAndSettle();

    expect(find.text('${l10n.labelAmount} (USD)'), findsOneWidget);
    expect(find.text(l10n.labelExchangeRate), findsOneWidget);
  });

  testWidgets('يعيد حقول السطر إلى الريال عند إلغاء العملة الأجنبية', (
    tester,
  ) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    final addCurrency = find.text(l10n.labelAddCurrency).first;
    await tester.ensureVisible(addCurrency);
    await tester.tap(addCurrency);
    await tester.pumpAndSettle();
    final usd = find.text('USD');
    await tester.ensureVisible(usd);
    await tester.tap(usd);
    await tester.pumpAndSettle();
    expect(find.text('${l10n.labelAmount} (USD)'), findsOneWidget);

    final selectedCurrency = find.text('${l10n.labelCurrency}: USD');
    await tester.ensureVisible(selectedCurrency);
    await tester.tap(selectedCurrency);
    await tester.pumpAndSettle();
    final sar = find.text('SAR');
    await tester.ensureVisible(sar);
    await tester.tap(sar);
    await tester.pumpAndSettle();

    expect(find.text('${l10n.labelAmount} (USD)'), findsNothing);
    expect(find.text(l10n.labelExchangeRate), findsNothing);
    expect(find.text(l10n.labelAddCurrency).first, findsOneWidget);
  });

  testWidgets('يرفض حفظ قيد غير متزن بعد اختيار حسابات الدليل', (tester) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).first,
      'قيد اختبار غير متزن',
    );
    final accountSelectors = find.byType(DropdownButtonFormField<String>);
    final debitAccountSelector = accountSelectors.at(0);
    await tester.ensureVisible(debitAccountSelector);
    await tester.tap(debitAccountSelector);
    await tester.pumpAndSettle();
    final cashAccount = find.text('1100 - النقدية').last;
    await tester.ensureVisible(cashAccount);
    await tester.tap(cashAccount);
    await tester.pumpAndSettle();

    final creditAccountSelector = accountSelectors.at(1);
    await tester.ensureVisible(creditAccountSelector);
    await tester.tap(creditAccountSelector);
    await tester.pumpAndSettle();
    final salesAccount = find.text('4100 - المبيعات').last;
    await tester.ensureVisible(salesAccount);
    await tester.tap(salesAccount);
    await tester.pumpAndSettle();

    final amountFields = find.byType(TextFormField);
    await tester.enterText(amountFields.at(4), '125');
    await tester.enterText(amountFields.at(7), '100');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    final saveButton = find.byWidgetPredicate(
      (widget) =>
          widget is AppEnhancedButton && widget.label == l10n.btnSaveEntry,
    );
    final saveAction = find.descendant(
      of: saveButton,
      matching: find.byType(InkWell),
    );
    final formScrollView = find
        .descendant(of: find.byType(Form), matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(
      saveAction,
      120,
      scrollable: formScrollView,
    );
    await tester.pumpAndSettle();
    expect(saveAction, findsOneWidget);
    await tester.tap(saveAction);
    await tester.pumpAndSettle();

    expect(find.text(l10n.errUnbalancedEntry), findsOneWidget);
  });

  testWidgets('يحفظ مسودة متزنة بقيد ذي طرفين متساويين', (tester) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'قيد مسودة متزن');
    final accountSelectors = find.byType(DropdownButtonFormField<String>);
    final formScrollView = find
        .descendant(of: find.byType(Form), matching: find.byType(Scrollable))
        .first;
    await tester.tap(accountSelectors.at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1100 - النقدية').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      accountSelectors.at(1),
      120,
      scrollable: formScrollView,
    );
    await tester.tap(accountSelectors.at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('4100 - المبيعات').last);
    await tester.pumpAndSettle();

    final amountFields = find.byType(TextFormField);
    await tester.enterText(amountFields.at(4), '125');
    await tester.enterText(amountFields.at(7), '125');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text(l10n.labelBalanced), findsOneWidget);

    final saveButton = find.byWidgetPredicate(
      (widget) =>
          widget is AppEnhancedButton && widget.label == l10n.btnSaveEntry,
    );
    final saveAction = find.descendant(
      of: saveButton,
      matching: find.byType(InkWell),
    );
    await tester.scrollUntilVisible(
      saveAction,
      120,
      scrollable: formScrollView,
    );
    await tester.pumpAndSettle();
    await tester.tap(saveAction);
    await tester.pump();

    expect(accountingService.draftEntries, hasLength(1));
    expect(accountingService.postedEntries, isEmpty);
    final entry = accountingService.draftEntries.single;
    expect(entry.status, JournalEntryStatus.draft);
    expect(entry.description, 'قيد مسودة متزن');
    expect(entry.isBalanced, isTrue);
    expect(entry.lines.map((line) => line.accountId), ['cash', 'sales']);
  });

  testWidgets('يرحّل القيد المتزن عبر الخدمة دون تجاوز فحص الإجماع', (
    tester,
  ) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'قيد ترحيل متزن');
    final accountSelectors = find.byType(DropdownButtonFormField<String>);
    final formScrollView = find
        .descendant(of: find.byType(Form), matching: find.byType(Scrollable))
        .first;

    await tester.tap(accountSelectors.at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1100 - النقدية').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      accountSelectors.at(1),
      120,
      scrollable: formScrollView,
    );
    await tester.tap(accountSelectors.at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('4100 - المبيعات').last);
    await tester.pumpAndSettle();

    final amountFields = find.byType(TextFormField);
    await tester.enterText(amountFields.at(4), '250');
    await tester.enterText(amountFields.at(7), '250');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    final postButton = find.byWidgetPredicate(
      (widget) =>
          widget is AppEnhancedButton && widget.label == l10n.btnPostEntry,
    );
    final postAction = find.descendant(
      of: postButton,
      matching: find.byType(InkWell),
    );
    await tester.scrollUntilVisible(
      postAction,
      120,
      scrollable: formScrollView,
    );
    await tester.tap(postAction);
    await tester.pumpAndSettle();

    expect(accountingService.postedEntries, hasLength(1));
    expect(accountingService.draftEntries, isEmpty);
    final entry = accountingService.postedEntries.single;
    expect(entry.status, JournalEntryStatus.posted);
    expect(entry.description, 'قيد ترحيل متزن');
    expect(entry.isBalanced, isTrue);
    expect(entry.lines.map((line) => line.accountId), ['cash', 'sales']);
    expect(accountingService.bypassCognitiveFlags.single, isFalse);
  });
}
