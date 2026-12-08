import 'package:basir_accounting_system/features/expenses/domain/entities/expense.dart';

/// Repository interface for expense operations.
///
/// Follows FORENSIC_ATLAS specifications for data access patterns.
abstract class ExpenseRepository {
  /// Returns expenses matching the optional inclusive date range, category, and status filters, ordered by expense date from newest to oldest.
  Future<List<Expense>> getExpenses({
    DateTime? startDate,
    DateTime? endDate,
    String? categoryId,
    String? status,
  });

  /// Get expense by ID.
  Future<Expense?> getExpenseById(String id);

  /// Adds the supplied expense with a generated identifier when needed and current creation and update timestamps.
  Future<Expense> createExpense(Expense expense);

  /// Replaces the stored expense with the same identifier and refreshes its update timestamp.
  Future<Expense> updateExpense(Expense expense);

  /// Delete an expense by ID (only if not posted).
  Future<bool> deleteExpense(String id);

  /// Returns the repository's active expense categories for callers that need available classification options.
  Future<List<ExpenseCategory>> getCategories();

  /// Returns stored expenses whose category identifier matches the supplied category ID.
  Future<List<Expense>> getExpensesByCategory(String categoryId);

  /// Summarizes expenses within the inclusive date range with total, count, average, and category and month totals.
  Future<ExpenseSummary> getExpenseSummary({
    required DateTime startDate,
    required DateTime endDate,
  });

  /// Get total expenses grouped by category for reporting.
  Future<Map<String, double>> getExpensesByCategories({
    required DateTime startDate,
    required DateTime endDate,
  });

  /// Post an approved expense to the General Ledger.
  Future<Expense> postToLedger(String expenseId);
}

/// Holds aggregate expense amounts and counts, including average amount and totals grouped by category and month.
class ExpenseSummary {
  /// Creates an [ExpenseSummary].
  const ExpenseSummary({
    required this.totalAmount,
    required this.count,
    required this.averageAmount,
    required this.byCategory,
    required this.byMonth,
  });

  /// Creates an empty [ExpenseSummary].
  factory ExpenseSummary.empty() => const ExpenseSummary(
    totalAmount: 0,
    count: 0,
    averageAmount: 0,
    byCategory: {},
    byMonth: {},
  );

  /// Total amount of expenses.
  final double totalAmount;

  /// Total count of expenses.
  final int count;

  /// Average amount per expense.
  final double averageAmount;

  /// Expenses broken down by category ID.
  final Map<String, double> byCategory;

  /// Expenses broken down by month (YYYY-MM).
  final Map<String, double> byMonth;
}
