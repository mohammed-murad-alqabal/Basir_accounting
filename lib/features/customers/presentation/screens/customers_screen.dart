import 'package:basir_accounting_system/core/assets/app_illustrations.dart';
import 'package:basir_accounting_system/core/extensions/context_extensions.dart';
import 'package:basir_accounting_system/core/theme/services/icon_customization_service.dart'; // Added
import 'package:basir_accounting_system/core/theme/tokens/index.dart';
import 'package:basir_accounting_system/features/customers/domain/entities/customer.dart';
import 'package:basir_accounting_system/features/customers/presentation/providers/customer_provider.dart';
import 'package:basir_accounting_system/features/customers/presentation/screens/customer_details_screen.dart';
import 'package:basir_accounting_system/features/customers/presentation/screens/customer_form_screen.dart';
import 'package:basir_accounting_system/features/onboarding/presentation/widgets/cognitive_overlay.dart';
import 'package:basir_accounting_system/shared/widgets/index.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// تعرض واجهة إدارة العملاء قائمة النتائج المفلترة، وتتيح البحث
/// وإضافة عميل وفتح تفاصيله مع متابعة البيانات عبر Riverpod.
class CustomersScreen extends ConsumerStatefulWidget {
  /// إنشاء شاشة العملاء
  const CustomersScreen({super.key});

  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customersAsync = ref.watch(filteredCustomersProvider);
    final appIcons = ref.watch(appIconsProvider);

    // Trigger Cognitive Hint on first load
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (customersAsync.hasValue &&
          customersAsync.value!.isEmpty &&
          _searchController.text.isEmpty) {
        showCognitiveHint(
          context,
          'ابدأ بإضافة عملائك لتتمكن من إصدار الفواتير لهم بسهولة. '
          'يمكنك استيرادهم من جهات الاتصال أيضاً.',
          title: 'إدارة العملاء',
        );
      }
    });

    return GlassScaffold(
      title: context.l10n.customersScreenTitle,
      actions: [
        IconButton(
          icon: Icon(appIcons.add, size: IconSizes.md),
          tooltip: context.l10n.customersAddTooltip,
          constraints: const BoxConstraints(
            minWidth: TouchTargets.minimum,
            minHeight: TouchTargets.minimum,
          ),
          padding: EdgeInsets.zero,
          onPressed: _addCustomer,
        ),
      ],
      body: Column(
        children: [
          // حقل البحث
          Padding(
            padding: const EdgeInsets.all(Spacing.lg),
            child: AppSearchField(
              controller: _searchController,
              hint: context.l10n.customersSearchHint,
              onChanged: (value) {
                ref.read(customerSearchProvider.notifier).state = value;
              },
              onClear: () {
                _searchController.clear();
                ref.read(customerSearchProvider.notifier).state = '';
              },
            ),
          ),

          // قائمة العملاء
          Expanded(
            child: customersAsync.when(
              data: _buildCustomersList,
              loading: () => const Center(child: AppLoadingIndicator()),
              error: (error, stack) => AppErrorWidget(
                message: context.l10n.errLoadCustomers(error.toString()),
                onRetry: () => ref.invalidate(customersProvider),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomersList(List<Customer> customers) {
    if (customers.isEmpty) {
      return const Center(child: EmptyStateIllustration(isCustomers: true));
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
      itemCount: customers.length,
      itemBuilder: (context, index) {
        final customer = customers[index];
        return Semantics(
          label:
              '${customer.name(isArabic: context.isArabic)}, '
              '${customer.email ?? ""}, '
              '${customer.phone ?? ""}',
          button: true,
          child: AppListCard(
            title: customer.name(isArabic: context.isArabic),
            subtitle: customer.email ?? '',
            trailing: customer.phone ?? '',
            leading: CircleAvatar(
              backgroundColor: AppColors.primary.withValues(alpha: 0.2),
              child: Text(
                customer.name(isArabic: context.isArabic).isNotEmpty
                    ? customer.name(isArabic: context.isArabic)[0]
                    : '؟',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ),
            onTap: () => _viewCustomerDetails(customer),
          ),
        );
      },
    );
  }

  Future<void> _addCustomer() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(builder: (context) => const CustomerFormScreen()),
    );

    if (result ?? false) {
      ref.invalidate(customersProvider);
    }
  }

  Future<void> _viewCustomerDetails(Customer customer) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (context) => CustomerDetailsScreen(customer: customer),
      ),
    );

    if (result ?? false) {
      ref.invalidate(customersProvider);
    }
  }
}
