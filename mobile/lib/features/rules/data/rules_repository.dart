import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/network/dio_provider.dart';
import '../../auth/data/auth_repository.dart';
import 'mock_rules_repository.dart';
import 'rules_models.dart';

export 'rules_models.dart';

/// `/api/groups/{groupId}/rules` (spec 0008).
abstract interface class RulesRepository {
  Future<List<RuleProposal>> list(String groupId);
  Future<RuleProposal> propose(String groupId, String text);
  Future<RuleProposal> vote(String groupId, String ruleId, bool approve);
}

class RemoteRulesRepository implements RulesRepository {
  RemoteRulesRepository(this._dio);
  final Dio _dio;

  String _rules(String groupId) => '/api/groups/$groupId/rules';

  @override
  Future<List<RuleProposal>> list(String groupId) => _call(() async {
    final response = await _dio.get<List<dynamic>>(_rules(groupId));
    return [
      for (final json in response.data!)
        RuleProposal.fromJson(json as Map<String, dynamic>),
    ];
  });

  @override
  Future<RuleProposal> propose(String groupId, String text) => _call(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      _rules(groupId),
      data: {'text': text},
    );
    return RuleProposal.fromJson(response.data!);
  });

  @override
  Future<RuleProposal> vote(String groupId, String ruleId, bool approve) =>
      _call(() async {
        final response = await _dio.post<Map<String, dynamic>>(
          '${_rules(groupId)}/$ruleId/votes',
          data: {'approve': approve},
        );
        return RuleProposal.fromJson(response.data!);
      });

  Future<T> _call<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}

final rulesRepositoryProvider = Provider<RulesRepository>((ref) {
  return ref.watch(appConfigProvider).useMock
      ? MockRulesRepository(ref.watch(authRepositoryProvider))
      : RemoteRulesRepository(ref.watch(dioProvider));
});
