import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/network/dio_provider.dart';
import '../../auth/data/auth_repository.dart';
import 'bill_models.dart';
import 'mock_bill_repository.dart';

export 'bill_models.dart';

/// `/api/groups/{groupId}/bills` (spec 0009). Hatalar `ApiException` olarak atılır.
abstract interface class BillRepository {
  Future<List<Bill>> list(String groupId);
  Future<Bill> create(String groupId, BillDraft draft);
  Future<Bill> update(String groupId, String billId, BillDraft draft);
  Future<void> delete(String groupId, String billId);

  /// `month` `YYYY-MM`; boşsa bulunulan ay.
  Future<List<BillPeriod>> periods(String groupId, {String? month});
  Future<BillPeriod> setAmount(String groupId, String periodId, int kurus);
  Future<BillPeriod> markPaid(String groupId, String periodId, String userId);
  Future<BillPeriod> unmarkPaid(String groupId, String periodId, String userId);
}

class RemoteBillRepository implements BillRepository {
  RemoteBillRepository(this._dio);
  final Dio _dio;

  String _bills(String groupId) => '/api/groups/$groupId/bills';
  String _period(String groupId, String periodId) =>
      '${_bills(groupId)}/periods/$periodId';

  @override
  Future<List<Bill>> list(String groupId) => _call(() async {
    final response = await _dio.get<List<dynamic>>(_bills(groupId));
    return [
      for (final json in response.data!)
        Bill.fromJson(json as Map<String, dynamic>),
    ];
  });

  @override
  Future<Bill> create(String groupId, BillDraft draft) => _call(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      _bills(groupId),
      data: draft.toJson(),
    );
    return Bill.fromJson(response.data!);
  });

  @override
  Future<Bill> update(String groupId, String billId, BillDraft draft) =>
      _call(() async {
        final response = await _dio.put<Map<String, dynamic>>(
          '${_bills(groupId)}/$billId',
          data: draft.toJson(),
        );
        return Bill.fromJson(response.data!);
      });

  @override
  Future<void> delete(String groupId, String billId) =>
      _call(() => _dio.delete<void>('${_bills(groupId)}/$billId'));

  @override
  Future<List<BillPeriod>> periods(String groupId, {String? month}) =>
      _call(() async {
        final response = await _dio.get<List<dynamic>>(
          '${_bills(groupId)}/periods',
          queryParameters: {'month': ?month},
        );
        return [
          for (final json in response.data!)
            BillPeriod.fromJson(json as Map<String, dynamic>),
        ];
      });

  @override
  Future<BillPeriod> setAmount(String groupId, String periodId, int kurus) =>
      _period$(
        () => _dio.put<Map<String, dynamic>>(
          '${_period(groupId, periodId)}/amount',
          data: {'amountKurus': kurus},
        ),
      );

  @override
  Future<BillPeriod> markPaid(String groupId, String periodId, String userId) =>
      _period$(
        () => _dio.put<Map<String, dynamic>>(
          '${_period(groupId, periodId)}/payments/$userId',
        ),
      );

  @override
  Future<BillPeriod> unmarkPaid(
    String groupId,
    String periodId,
    String userId,
  ) => _period$(
    () => _dio.delete<Map<String, dynamic>>(
      '${_period(groupId, periodId)}/payments/$userId',
    ),
  );

  Future<BillPeriod> _period$(
    Future<Response<Map<String, dynamic>>> Function() request,
  ) => _call(() async => BillPeriod.fromJson((await request()).data!));

  Future<T> _call<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}

final billRepositoryProvider = Provider<BillRepository>((ref) {
  return ref.watch(appConfigProvider).useMock
      ? MockBillRepository(ref.watch(authRepositoryProvider))
      : RemoteBillRepository(ref.watch(dioProvider));
});
