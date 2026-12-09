import 'package:dio/dio.dart';

import '../../../core/errors/api_exception.dart';
import 'expense_models.dart';
import 'expense_repository.dart';

/// Gerçek API. Rotalar (sunucu tarafı UC4 ile gelir):
/// `GET /api/groups/{id}/members`, `GET|POST /api/groups/{id}/expenses`,
/// `PUT|DELETE /api/groups/{id}/expenses/{expenseId}`.
class RemoteExpenseRepository implements ExpenseRepository {
  RemoteExpenseRepository(this._dio);

  final Dio _dio;

  @override
  Future<List<ExpenseMember>> members(String groupId) => _guard(() async {
    final response = await _dio.get<List<dynamic>>(
      '/api/groups/$groupId/members',
    );
    return [
      for (final m in response.data!)
        ExpenseMember.fromJson(m as Map<String, dynamic>),
    ];
  });

  @override
  Future<List<Expense>> list(String groupId) => _guard(() async {
    final response = await _dio.get<List<dynamic>>(
      '/api/groups/$groupId/expenses',
    );
    return [
      for (final e in response.data!)
        Expense.fromJson(e as Map<String, dynamic>),
    ];
  });

  @override
  Future<Expense> create(String groupId, ExpenseDraft draft) =>
      _guard(() async {
        final response = await _dio.post<Map<String, dynamic>>(
          '/api/groups/$groupId/expenses',
          data: draft.toJson(),
        );
        return Expense.fromJson(response.data!);
      });

  @override
  Future<Expense> update(
    String groupId,
    String expenseId,
    ExpenseDraft draft,
  ) => _guard(() async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/api/groups/$groupId/expenses/$expenseId',
      data: draft.toJson(),
    );
    return Expense.fromJson(response.data!);
  });

  @override
  Future<void> delete(String groupId, String expenseId) => _guard(
    () => _dio.delete<void>('/api/groups/$groupId/expenses/$expenseId'),
  );

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
