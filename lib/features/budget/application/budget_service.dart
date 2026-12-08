import 'package:basir_accounting_system/features/budget/domain/entities/budget.dart';
import 'package:basir_accounting_system/features/budget/domain/repositories/budget_repository.dart';
import 'package:decimal/decimal.dart';

/// تنسق الخدمة عمليات الميزانيات عبر المستودع، وتوفر جلبها وحفظها وحذفها وحساب مبالغها ونسب الإنفاق.
class BudgetService {
  /// إنشاء خدمة ميزانية مع الحقن للمستودع
  BudgetService(this._budgetRepo);
  final BudgetRepository _budgetRepo;

  /// يجلب الميزانيات من المستودع ثم يعيد العناصر التي تحمل حالة التفعيل فقط.
  Future<List<Budget>> getActiveBudgets() async {
    final budgets = await _budgetRepo.getBudgets();
    return budgets.where((b) => b.isActive).toList();
  }

  /// جلب ميزانية محددة بالمعرف
  Future<Budget?> getBudget(String id) async => _budgetRepo.getBudget(id);

  /// يمرر الميزانية إلى المستودع لحفظها، سواء كانت جديدة أو موجودة مسبقاً.
  Future<void> createOrUpdateBudget(Budget budget) async {
    await _budgetRepo.saveBudget(budget);
  }

  /// يطلب من المستودع حذف الميزانية المحددة باستخدام المعرّف الذي يمرره المستدعي.
  Future<void> deleteBudget(String id) async {
    await _budgetRepo.deleteBudget(id);
  }

  /// يطرح المبلغ المصروف من الحد المحدد للميزانية ليحسب القيمة المتبقية منها.
  Decimal getRemainingAmount(Budget budget) =>
      budget.limitAmount - budget.spentAmount;

  /// التحقق مما إذا كان الصرف قد تجاوز عتبة التنبيه (PRD BUD-003)
  bool isAlertTriggered(Budget budget) {
    if (budget.limitAmount == Decimal.zero) return false;
    final ratio = budget.spentAmount.toDouble() / budget.limitAmount.toDouble();
    return ratio >= budget.alertThreshold;
  }

  /// يحسب نسبة المبلغ المصروف إلى حد الميزانية مضروبة في مئة، ويعيد صفراً عندما يكون الحد صفراً.
  double getSpentPercentage(Budget budget) {
    if (budget.limitAmount == Decimal.zero) return 0;
    return (budget.spentAmount.toDouble() / budget.limitAmount.toDouble()) *
        100;
  }
}
