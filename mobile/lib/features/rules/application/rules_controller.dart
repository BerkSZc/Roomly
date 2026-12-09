import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/rules_repository.dart';

/// Bir alanın kural önerileri. Öneri ve oydan sonra liste sunucudan yeniden
/// okunur; böylece sıra, sayılar ve diğer üyelerin oyları güncel kalır.
/// İşlem hatası (`ApiException`) çağırana iletilir.
class RulesController extends AsyncNotifier<List<RuleProposal>> {
  RulesController(this.groupId);

  final String groupId;

  RulesRepository get _repository => ref.read(rulesRepositoryProvider);

  @override
  Future<List<RuleProposal>> build() =>
      ref.watch(rulesRepositoryProvider).list(groupId);

  Future<void> propose(String text) async {
    await _repository.propose(groupId, text);
    await refresh();
  }

  Future<RuleProposal> vote(RuleProposal rule, bool approve) async {
    final updated = await _repository.vote(groupId, rule.id, approve);
    await refresh();
    return updated;
  }

  Future<void> refresh() async {
    state = AsyncData(await _repository.list(groupId));
  }
}

final rulesProvider = AsyncNotifierProvider.autoDispose
    .family<RulesController, List<RuleProposal>, String>(
      RulesController.new,
      retry: (_, _) => null,
    );
