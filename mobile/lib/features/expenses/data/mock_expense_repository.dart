import '../../../core/auth/session.dart';
import '../../../core/errors/api_exception.dart';
import 'expense_models.dart';
import 'expense_repository.dart';

/// Bellekte çalışan sahte backend (`USE_MOCK=true`). Sunucudaki kuralları aynen uygular:
/// tutar > 0, yüzde / tutar toplamı, yalnızca ekleyen kişi ya da Yönetici düzenler / siler.
class MockExpenseRepository implements ExpenseRepository {
  MockExpenseRepository({
    required this._currentUser,
    List<Expense> seed = const [],
  }) : _expenses = [...seed];

  /// Demo grubundaki diğer üyeler.
  static const roommates = [
    ExpenseMember(userId: 'mock-user-ayse', displayName: 'Ayşe'),
    ExpenseMember(userId: 'mock-user-can', displayName: 'Can'),
  ];

  final CurrentUser Function() _currentUser;
  final List<Expense> _expenses;
  int _nextId = 0;

  List<ExpenseMember> get _members {
    final me = _currentUser();
    return [
      ExpenseMember(userId: me.id, displayName: me.displayName),
      ...roommates,
    ];
  }

  @override
  Future<List<ExpenseMember>> members(String groupId) async => _members;

  @override
  Future<List<Expense>> list(String groupId) async =>
      [..._expenses]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  @override
  Future<Expense> create(String groupId, ExpenseDraft draft) async {
    final me = _currentUser();
    _validate(draft);
    final expense = _build(
      'mock-expense-${++_nextId}',
      draft,
      me.id,
      me.displayName,
      DateTime.now(),
    );
    _expenses.add(expense);
    return expense;
  }

  @override
  Future<Expense> update(
    String groupId,
    String expenseId,
    ExpenseDraft draft,
  ) async {
    final existing = _find(expenseId);
    _requireOwnerOrAdmin(existing);
    _validate(draft);
    final updated = _build(
      existing.id,
      draft,
      existing.paidById,
      existing.paidByName,
      existing.createdAt,
    );
    _expenses[_expenses.indexOf(existing)] = updated;
    return updated;
  }

  @override
  Future<void> delete(String groupId, String expenseId) async {
    final existing = _find(expenseId);
    _requireOwnerOrAdmin(existing);
    _expenses.remove(existing);
  }

  Expense _find(String id) => _expenses.firstWhere(
    (e) => e.id == id,
    orElse: () => throw const ApiException(
      code: 'EXPENSE_NOT_FOUND',
      message: 'Gider bulunamadı.',
      status: 404,
    ),
  );

  void _requireOwnerOrAdmin(Expense expense) {
    final me = _currentUser();
    final allowed = canModifyExpense(
      expense: expense,
      userId: me.id,
      isAdmin: me.group?.isAdmin ?? false,
    );
    if (!allowed) {
      throw const ApiException(
        code: 'EXPENSE_FORBIDDEN',
        message:
            'Bu gideri yalnızca ekleyen kişi ya da yönetici değiştirebilir.',
        status: 403,
      );
    }
  }

  /// Sunucudaki gibi: tutar > 0, paylar toplamı gider tutarı, yüzde bölüşümünde yüzdeler toplamı 100.
  void _validate(ExpenseDraft draft) {
    final shareSum = draft.shares.values.fold<int>(0, (s, v) => s + v);
    final percentSum = draft.percentBp.values.fold<int>(0, (s, v) => s + v);
    final String? error;
    if (draft.amountKurus <= 0) {
      error = 'Tutar 0\'dan büyük olmalı.';
    } else if (draft.shares.isEmpty) {
      error = 'Bölüşüme en az bir kişi dahil et.';
    } else if (shareSum != draft.amountKurus) {
      error = 'Payların toplamı gider tutarına eşit olmalı.';
    } else if (draft.splitType == SplitType.percent && percentSum != 10000) {
      error = 'Yüzdelerin toplamı 100 olmalı.';
    } else {
      error = null;
    }
    if (error != null) {
      throw ApiException(code: 'INVALID_SPLIT', message: error, status: 400);
    }
  }

  Expense _build(
    String id,
    ExpenseDraft draft,
    String payerId,
    String payerName,
    DateTime createdAt,
  ) {
    final names = {for (final m in _members) m.userId: m.displayName};
    return Expense(
      id: id,
      description: draft.description,
      category: draft.category,
      amountKurus: draft.amountKurus,
      splitType: draft.splitType,
      paidById: payerId,
      paidByName: payerName,
      createdAt: createdAt,
      shares: [
        for (final e in draft.shares.entries)
          ExpenseShare(
            userId: e.key,
            displayName: names[e.key] ?? e.key,
            amountKurus: e.value,
            percentBp: draft.percentBp[e.key],
          ),
      ],
    );
  }
}
