import 'package:basir_accounting_system/core/theme/services/icon_customization_service.dart';
import 'package:basir_accounting_system/core/theme/tokens/index.dart';
import 'package:basir_accounting_system/features/navigation/presentation/widgets/omnibar.dart';
import 'package:basir_accounting_system/l10n/app_localizations.dart';
import 'package:basir_accounting_system/shared/widgets/app_shell.dart';
import 'package:basir_accounting_system/shared/widgets/basir_sidebar.dart';
import 'package:basir_accounting_system/shared/widgets/basir_topbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// أداة بناء ودجت اختباري بمحيط ProviderScope وتهيئة l10n
Widget buildShell({
  Widget? child,
  double width = 1280,
  String locale = 'ar',
  bool rtl = true,
  bool sidebarCollapsedDefault = false,

  /// مفتاح فريد لإجبار Riverpod على إعادة إنشاء ProviderContainer عند إعادة
  /// البناء (pumpWidget جديد بقيم overrides مختلفة)
  Key? providerKey,
}) => MaterialApp(
  locale: Locale(locale),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: const [Locale('ar'), Locale('en')],
  home: Directionality(
    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
    child: ProviderScope(
      key: providerKey ?? UniqueKey(),
      overrides: [
        appIconsProvider.overrideWith((ref) => const MaterialAppIcons()),
        // يجب إبقاء نفس عدد الـ overrides في كل إعادة بناء (riverpod لا يسمح بتغيير العدد)
        sidebarCollapsedProvider.overrideWith((ref) => sidebarCollapsedDefault),
      ],
      child: MediaQuery(
        data: MediaQueryData(size: Size(width, 800)),
        child: Scaffold(body: child ?? const BasirAppShell()),
      ),
    ),
  ),
);

/// يضبط حجم سطح الاختبار الفعلي قبل pumpWidget (MediaQueryData وحده لا يحدد قيود السطح)
void setTestSurfaceSize(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
}

AppLocalizations l10nFor(WidgetTester tester) =>
    AppLocalizations.of(tester.element(find.byType(BasirAppShell).first));

void main() {
  group('BasirAppShell responsive behavior', () {
    testWidgets('renders desktop layout at width >= 900', (tester) async {
      setTestSurfaceSize(tester, 1024);
      await tester.pumpWidget(buildShell(width: 1024));
      await tester.pumpAndSettle();

      expect(find.byType(BasirSidebar), findsOneWidget);
      expect(find.byType(BasirTopBar), findsOneWidget);
      expect(find.byType(BottomNavigationBar), findsNothing);
      expect(find.byType(BasirAppShell), findsOneWidget);
    });

    testWidgets('renders mobile layout below 900px', (tester) async {
      setTestSurfaceSize(tester, 390);
      await tester.pumpWidget(buildShell(width: 390));
      await tester.pumpAndSettle();

      expect(find.byType(BasirTopBar), findsOneWidget);
      expect(find.byType(BasirSidebar), findsNothing);
      expect(find.byKey(const Key('mobile-navigation')), findsOneWidget);

      final semanticsHandle = tester.ensureSemantics();
      final settingsItem = find.byKey(const ValueKey('mobile-nav-7'));
      await tester.ensureVisible(settingsItem);
      await tester.pumpAndSettle();

      final settingsLabel = l10nFor(tester).navSettings;
      final settingsSemantics = tester.getSemantics(settingsItem);
      expect(settingsSemantics.label, settingsLabel);
      expect(
        settingsSemantics.getSemanticsData().hasAction(SemanticsAction.tap),
        isTrue,
      );
      expect(find.bySemanticsLabel(settingsLabel), findsOneWidget);
      semanticsHandle.dispose();
    });

    testWidgets('mobile navigation changes the selected unit', (tester) async {
      setTestSurfaceSize(tester, 600);
      await tester.pumpWidget(buildShell(width: 600));
      await tester.pumpAndSettle();

      await tester.tap(find.text(l10nFor(tester).navInvoices).last);
      await tester.pumpAndSettle();

      final selectedInvoiceItem = tester.widget<Semantics>(
        find.byKey(const ValueKey('mobile-nav-1')),
      );
      expect(selectedInvoiceItem.properties.selected, isTrue);
    });

    testWidgets('displays all 8 unit screens in desktop layout', (
      tester,
    ) async {
      setTestSurfaceSize(tester, 1280);
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      // IndexedStack يعرض كل الشاشات (مع إخفاء غير النشطة)
      expect(
        tester.widgetList<IndexedStack>(find.byType(IndexedStack)).length,
        greaterThanOrEqualTo(1),
      );
      final stack = tester.widget<IndexedStack>(
        find.byType(IndexedStack).first,
      );
      expect(stack.children.length, 8);
    });

    testWidgets('sidebar collapses to icon-only width when toggled', (
      tester,
    ) async {
      setTestSurfaceSize(tester, 1280);
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      // العرض الموسّع: الشريط الجانبي يشغل kSidebarExpandedWidth من إجمالي الصف
      final sidebarRenderBoxBefore = tester
          .renderObject<RenderBox>(find.byType(BasirSidebar))
          .size;
      expect(sidebarRenderBoxBefore.width, kSidebarExpandedWidth);

      await tester.pumpWidget(
        buildShell(
          sidebarCollapsedDefault: true,
          providerKey: const Key('collapsed'),
        ),
      );
      await tester.pumpAndSettle();

      // العرض المطوي: أيقونات فقط
      final sidebarRenderBoxAfter = tester
          .renderObject<RenderBox>(find.byType(BasirSidebar))
          .size;
      expect(sidebarRenderBoxAfter.width, kSidebarCollapsedWidth);
    });

    testWidgets('toggle button announces its action for accessibility', (
      tester,
    ) async {
      setTestSurfaceSize(tester, 1280);
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      final toggleSemantics = find.descendant(
        of: find.byType(BasirSidebar),
        matching: find.bySemanticsLabel('طي/فتح شريط التنقل'),
      );
      expect(toggleSemantics, findsAtLeastNWidgets(1));
    });
  });

  group('BasirSidebar navigation items', () {
    testWidgets('renders 8 nav items with icons and labels', (tester) async {
      setTestSurfaceSize(tester, 1280);
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      // 8 بنود تنقل
      expect(
        find.descendant(
          of: find.byType(BasirSidebar),
          matching: find.byType(InkWell),
        ),
        findsNWidgets(8),
      );

      // التسميات الفعلية من موارد الترجمة.
      final l10n = l10nFor(tester);
      expect(find.text(l10n.navHome), findsOneWidget);
      expect(find.text(l10n.navInvoices), findsOneWidget);
      expect(find.text(l10n.navVendors), findsOneWidget);
      expect(find.text(l10n.navCustomers), findsOneWidget);
      expect(find.text(l10n.navInventory), findsOneWidget);
      expect(find.text(l10n.navAssets), findsOneWidget);
      expect(find.text(l10n.navReports), findsOneWidget);
      expect(find.text(l10n.navSettings), findsOneWidget);
    });

    testWidgets('active item uses brand primary color for contrast', (
      tester,
    ) async {
      setTestSurfaceSize(tester, 1280);
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      // البند النشط (الأول) يحتوي خلفية primaryLight (لون فاتح من الهوية)
      final activeContainers = find.descendant(
        of: find.byType(BasirSidebar),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is AnimatedContainer &&
              (widget.decoration! as BoxDecoration).color ==
                  AppColors.primaryLight,
        ),
      );
      expect(activeContainers, findsOneWidget);
    });

    testWidgets('navigates to the selected unit from the sidebar', (
      tester,
    ) async {
      setTestSurfaceSize(tester, 1280);
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      await tester.tap(
        find
            .descendant(
              of: find.byType(BasirSidebar),
              matching: find.byType(InkWell),
            )
            .at(1),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(BasirSidebar),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Semantics &&
                (widget.properties.selected ?? false) &&
                (widget.properties.label ?? '').contains(
                  l10nFor(tester).navInvoices,
                ),
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('highlights selected item semantically', (tester) async {
      setTestSurfaceSize(tester, 1280);
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(BasirSidebar),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Semantics &&
                (widget.properties.selected ?? false) &&
                (widget.properties.label ?? '').contains('الرئيسية'),
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('shows Basir brand header with system title', (tester) async {
      setTestSurfaceSize(tester, 1280);
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      expect(find.text('نظام بصير المحاسبي'), findsOneWidget);
      expect(find.byIcon(Icons.auto_awesome), findsOneWidget);
    });
  });

  group('BasirTopBar work context', () {
    testWidgets('displays org/branch/period context chips', (tester) async {
      setTestSurfaceSize(tester, 1280);
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      // الشرائح تعرض القيم الافتراضية (المؤسسة/الفرع/الفترة)
      expect(find.text('المؤسسة الافتراضية'), findsWidgets);
      expect(find.text('الفرع الرئيسي'), findsWidgets);
      expect(find.text('الفترة المالية الحالية'), findsWidgets);

      expect(find.byIcon(Icons.business_outlined), findsOneWidget);
      expect(find.byIcon(Icons.account_tree_outlined), findsOneWidget);
      expect(find.byIcon(Icons.calendar_month_outlined), findsOneWidget);
    });

    testWidgets('displays custom org/branch/period when provided', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildShell(
          child: Builder(
            builder: (context) => BasirTopBar(
              appIcons: null,
              l10n: AppLocalizations.of(context),
              collapsed: false,
              orgName: 'شركة بصير للتجارة',
              branchName: 'فرع الرياض',
              periodName: 'الفترة 2026',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('شركة بصير للتجارة'), findsOneWidget);
      expect(find.text('فرع الرياض'), findsOneWidget);
      expect(find.text('الفترة 2026'), findsOneWidget);
    });

    testWidgets('provides global search field placeholder', (tester) async {
      setTestSurfaceSize(tester, 1280);
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      expect(find.byType(BasirGlobalSearchField), findsOneWidget);
      expect(
        find.text('ابحث في الفواتير والعملاء والأصناف...'),
        findsOneWidget,
      );
    });

    testWidgets('opens the global Omnibar from the search field', (
      tester,
    ) async {
      setTestSurfaceSize(tester, 1280);
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      await tester.tap(find.byType(BasirGlobalSearchField));
      await tester.pumpAndSettle();

      expect(find.byType(Omnibar), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Omnibar),
          matching: find.byType(TextField),
        ),
        findsOneWidget,
      );
    });

    testWidgets('chips are announced for accessibility', (tester) async {
      setTestSurfaceSize(tester, 1280);
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      final semanticsHandle = tester.ensureSemantics();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      final semantics = tester.getSemantics(find.byType(BasirTopBar).first);
      // Semantics الشرائح مدموجة مع الزر (button: true) ومحتواها النصي،
      // لذا تُجمع كل الـ labels المدموجة ثم يُتحقق من احتواء كل شريحة عنوانها
      final collectedLabels = <String>[];
      semantics.visitChildren((node) {
        final label = node.label;
        if (label.contains(':')) {
          collectedLabels.add(label);
        }
        return true;
      });
      expect(
        collectedLabels.any((l) => l.contains('المؤسسة: المؤسسة الافتراضية')),
        isTrue,
      );
      expect(
        collectedLabels.any((l) => l.contains('الفرع: الفرع الرئيسي')),
        isTrue,
      );
      expect(
        collectedLabels.any((l) => l.contains('الفترة المالية الحالية')),
        isTrue,
      );
      semanticsHandle.dispose();
    });
  });

  group('BasirAppShell localization', () {
    testWidgets('renders English labels in EN locale', (tester) async {
      setTestSurfaceSize(tester, 1280);
      await tester.pumpWidget(buildShell(locale: 'en'));
      await tester.pumpAndSettle();

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Invoices'), findsOneWidget);
      expect(find.text('Reports'), findsOneWidget);
      expect(find.text('Default Organization'), findsWidgets);
      expect(find.text('Search invoices, customers, items...'), findsOneWidget);
    });

    testWidgets('renders topbar in mobile layout too', (tester) async {
      setTestSurfaceSize(tester, 1280);
      setTestSurfaceSize(tester, 480);
      await tester.pumpWidget(buildShell(width: 480, locale: 'en'));
      await tester.pumpAndSettle();
      expect(find.byType(BasirTopBar), findsOneWidget);
      // في الشاشات الضيقة (<1048px) تُطوى نصوص الشرائح إلى الأيقونات فقط،
      // لذا نتحقق من الإعلان الصوتي (Semantics) بدلًا من النص المرئي
      expect(find.bySemanticsLabel('Branch: Main Branch'), findsWidgets);
      expect(find.byKey(const Key('mobile-navigation')), findsOneWidget);
    });
  });

  group('BasirTopBar responsive and feedback behavior', () {
    testWidgets('collapses context chip labels below the label breakpoint', (
      tester,
    ) async {
      setTestSurfaceSize(tester, kChipLabelBreakpoint - 1);
      await tester.pumpWidget(buildShell(width: kChipLabelBreakpoint - 1));
      await tester.pumpAndSettle();

      expect(find.text('المؤسسة الافتراضية'), findsNothing);
      expect(find.text('الفرع الرئيسي'), findsNothing);
      expect(find.text('الفترة المالية الحالية'), findsNothing);
      expect(
        find.bySemanticsLabel('المؤسسة: المؤسسة الافتراضية'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('الفرع: الفرع الرئيسي'), findsOneWidget);
      expect(
        find.bySemanticsLabel('الفترة: الفترة المالية الحالية'),
        findsOneWidget,
      );
    });

    testWidgets('notification action provides visible feedback', (
      tester,
    ) async {
      setTestSurfaceSize(tester, 1280);
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('الإشعارات'));
      await tester.pump();

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('الإشعارات'), findsOneWidget);
    });
  });

  group('BasirSidebar collapsed accessibility behavior', () {
    testWidgets('keeps navigation labels accessible when visually collapsed', (
      tester,
    ) async {
      setTestSurfaceSize(tester, 1280);
      await tester.pumpWidget(
        buildShell(
          sidebarCollapsedDefault: true,
          providerKey: const Key('accessibility-collapsed'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('الفواتير'), findsNothing);
      expect(find.bySemanticsLabel('الفواتير'), findsOneWidget);
      expect(find.bySemanticsLabel('طي/فتح شريط التنقل'), findsOneWidget);
    });
  });

  group('navigation constants', () {
    test('sidebar constants match the executive blueprint grid', () {
      expect(kDesktopBreakpoint, 900);
      expect(kSidebarCollapsedWidth, 68);
      expect(kSidebarExpandedWidth, 232);
      expect(kTopBarHeight, 56);
      expect(basirSidebarItems.length, 8);
    });

    test('sidebar width helper responds to collapse state', () {
      expect(sidebarWidthOf(collapsed: false), kSidebarExpandedWidth);
      expect(sidebarWidthOf(collapsed: true), kSidebarCollapsedWidth);
    });
  });
}
