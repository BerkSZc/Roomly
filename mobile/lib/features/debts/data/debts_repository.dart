import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/network/dio_provider.dart';
import '../../auth/data/auth_repository.dart';
import 'debt_models.dart';
import 'mock_debts_repository.dart';

export 'debt_models.dart';

/// `/api/groups/{groupId}/debts` (spec 0009).
abstract interface class DebtsRepository {
  Future<DebtOverview> overview(String groupId);

  Future<Debt> add(
    String groupId, {
    required String debtorUserId,
    required String creditorUserId,
    required double amount,
    required String description,
  });

  Future<Debt> requestSettlement(String groupId, String debtId);

  Future<Debt> confirm(String groupId, String debtId);

  Future<Debt> reject(String groupId, String debtId);

  Future<void> delete(String groupId, String debtId);
}

class RemoteDebtsRepository implements DebtsRepository {
  RemoteDebtsRepository(this._dio);
  final Dio _dio;

  String _debts(String groupId) => '/api/groups/$groupId/debts';
  String _debt(String groupId, String debtId) => '${_debts(groupId)}/$debtId';

  @override
  Future<DebtOverview> overview(String groupId) => _call(() async {
    final response = await _dio.get<Map<String, dynamic>>(_debts(groupId));
    return DebtOverview.fromJson(response.data!);
  });

  @override
  Future<Debt> add(
    String groupId, {
    required String debtorUserId,
    required String creditorUserId,
    required double amount,
    required String description,
  }) => _call(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      _debts(groupId),
      data: {
        'debtorUserId': debtorUserId,
        'creditorUserId': creditorUserId,
        'amount': amount,
        'description': description,
      },
    );
    return Debt.fromJson(response.data!);
  });

  @override
  Future<Debt> requestSettlement(String groupId, String debtId) =>
      _post(groupId, debtId, 'settle-request');

  @override
  Future<Debt> confirm(String groupId, String debtId) =>
      _post(groupId, debtId, 'confirm');

  @override
  Future<Debt> reject(String groupId, String debtId) =>
      _post(groupId, debtId, 'reject');

  @override
  Future<void> delete(String groupId, String debtId) =>
      _call(() => _dio.delete<void>(_debt(groupId, debtId)));

  Future<Debt> _post(String groupId, String debtId, String action) =>
      _call(() async {
        final response = await _dio.post<Map<String, dynamic>>(
          '${_debt(groupId, debtId)}/$action',
        );
        return Debt.fromJson(response.data!);
      });

  Future<T> _call<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}

final debtsRepositoryProvider = Provider<DebtsRepository>((ref) {
  return ref.watch(appConfigProvider).useMock
      ? MockDebtsRepository(ref.watch(authRepositoryProvider))
      : RemoteDebtsRepository(ref.watch(dioProvider));
});
