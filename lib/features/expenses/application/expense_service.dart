import 'package:basir_accounting_system/features/expenses/data/repositories/expense_repository_impl.dart';
import 'package:basir_accounting_system/features/expenses/domain/entities/expense.dart';
import 'package:basir_accounting_system/features/expenses/domain/repositories/expense_repository.dart';
import 'package:decimal/decimal.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'expense_service.g.dart';

/// Expense service following FORENSIC_ATLAS Screen 066 specifications.
///
/// Handles business logic for expense management including:
/// - CRUD operations
/// - Categorization
/// - GL posting
/// - Reporting
@riverpod
ExpenseService expenseService(ExpenseServiceRef ref) =>
    ExpenseService(ExpenseRepositoryImpl());

/// Coordinates expense operations by delegating persistence and filtering to the injected repository.
class ExpenseService {
  /// Creates the [ExpenseService].
  ExpenseService(this._repository);
  final ExpenseRepository _repository;

  /// Returns expenses from the repository using any supplied date, category, and status filters.
  Future<List<Expense>> getExpenses({
    DateTime? startDate,
    DateTime? endDate,
    String? categoryId,
    String? status,
  }) => _repository.getExpenses(
    startDate: startDate,
    endDate: endDate,
    categoryId: categoryId,
    status: status,
  );

  /// Get expense by ID
  Future<Expense?> getExpenseById(String id) => _repository.getExpenseById(id);

  /// Builds an expense from the supplied fields and sends it to the repository for creation.
  Future<Expense> createExpense({
    required String description,
    required Decimal amount,
    required String currencyCode,
    required DateTime expenseDate,
    required String categoryId,
    String? vendorId,
    String? vendorName,
    String? receiptUrl,
    String? notes,
    bool isRecurring = false,
    DateTime? recurringEndDate,
    String? createdBy,
  }) {
    final expense = Expense(
      id: '',
      description: description,
      amount: amount,
      currencyCode: currencyCode,
      expenseDate: expenseDate,
      categoryId: categoryId,
      vendorId: vendorId,
      vendorName: vendorName,
      receiptUrl: receiptUrl,
      notes: notes,
      isRecurring: isRecurring,
      recurringEndDate: recurringEndDate,
      createdBy: createdBy,
    );

    return _repository.createExpense(expense);
  }

  /// Updates an unposted expense through the repository and refuses changes when it is already posted.
  Future<Expense> updateExpense(Expense expense) {
    if (expense.isPosted) {
      throw Exception('Cannot update posted expense');
    }
    return _repository.updateExpense(expense);
  }

  /// Requests deletion of the expense identified by its ID and returns the repository's deletion result.
  Future<bool> deleteExpense(String id) => _repository.deleteExpense(id);

  /// Looks up an expense by ID, marks its status as approved, then saves it through the repository.
  Future<Expense> approveExpense(String id) async {
    final expense = await _repository.getExpenseById(id);
    if (expense == null) {
      throw Exception('Expense not found');
    }

    return _repository.updateExpense(expense.copyWith(status: 'approved'));
  }

  /// Looks up an expense by ID, marks it rejected, appends an optional reason to its notes, and saves it.
  Future<Expense> rejectExpense(String id, {String? reason}) async {
    final expense = await _repository.getExpenseById(id);
    if (expense == null) {
      throw Exception('Expense not found');
    }

    return _repository.updateExpense(
      expense.copyWith(
        status: 'rejected',
        notes: reason != null
            ? '${expense.notes ?? ''}\nRejected: $reason'
            : expense.notes,
      ),
    );
  }

  /// Delegates posting of the identified expense to the repository and returns the resulting expense.
  Future<Expense> postToLedger(String expenseId) =>
      _repository.postToLedger(expenseId);

  /// Retrieves the expense categories exposed by the repository for use in expense classification.
  Future<List<ExpenseCategory>> getCategories() => _repository.getCategories();

  /// Requests an expense summary from the repository for the required start and end dates.
  Future<ExpenseSummary> getExpenseSummary({
    required DateTime startDate,
    required DateTime endDate,
  }) => _repository.getExpenseSummary(startDate: startDate, endDate: endDate);

  /// Get expenses by category for pie chart
  Future<Map<String, double>> getExpensesByCategories({
    required DateTime startDate,
    required DateTime endDate,
  }) => _repository.getExpensesByCategories(
    startDate: startDate,
    endDate: endDate,
  );

  /// Loads expenses dated from the start through the final second of the current calendar month.
  Future<List<Expense>> getCurrentMonthExpenses() {
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month);
    final endOfMonth = DateTime(now.year, now.month + 1, 0, 23, 59, 59);

    return getExpenses(startDate: startOfMonth, endDate: endOfMonth);
  }

  /// Loads expenses dated from the start through the final second of the current calendar year.
  Future<List<Expense>> getCurrentYearExpenses() {
    final now = DateTime.now();
    final startOfYear = DateTime(now.year);
    final endOfYear = DateTime(now.year, 12, 31, 23, 59, 59);

    return getExpenses(startDate: startOfYear, endDate: endOfYear);
  }
}
