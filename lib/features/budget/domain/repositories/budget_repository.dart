import 'package:basir_accounting_system/features/budget/domain/entities/budget.dart';

/// واجهة مستودع الميزانية (PRD BUD-001)
abstract class BudgetRepository {
  /// يعيد قائمة بجميع الميزانيات التي يوفرها المستودع للطبقات المستفيدة دون تصفية حسب الحالة.
  Future<List<Budget>> getBudgets();

  /// جلب ميزانية محددة بالمعرف
  Future<Budget?> getBudget(String id);

  /// يعرّف عملية حفظ الميزانية أو تحديث سجلها، لتنفذها الطبقة التي تطبق المستودع.
  Future<void> saveBudget(Budget budget);

  /// يعرّف حذف الميزانية التي يحددها المعرّف، لتنفذه الطبقة التي تطبق هذا المستودع.
  Future<void> deleteBudget(String id);
}
