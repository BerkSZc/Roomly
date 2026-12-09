import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/debts_repository.dart';

/// Bir alanın borç özeti. İşlemden sonra özet sunucudan yeniden okunur; böylece
/// bakiye, sıra ve diğer üyelerin değişiklikleri sunucuyla aynı kalır. İşlem
/// hatası (`ApiException`) çağırana iletilir, liste olduğu gibi kalır.
class DebtsController extends AsyncNotifier<DebtOverview> {
  DebtsController(this.groupId);

  final String groupId;

  DebtsRepository get _repository => ref.read(debtsRepositoryProvider);

  @override
  Future<DebtOverview> build() =>
      ref.watch(debtsRepositoryProvider).overview(groupId);

  Future<void> add({
    required String debtorUserId,
    required String creditorUserId,
    required double amount,
    required String description,
  }) => _mutate(
    () => _repository.add(
      groupId,
      debtorUserId: debtorUserId,
      creditorUserId: creditorUserId,
      amount: amount,
      description: description,
    ),
  );

  Future<void> requestSettlement(Debt debt) =>
      _mutate(() => _repository.requestSettlement(groupId, debt.id));

  Future<void> confirm(Debt debt) =>
      _mutate(() => _repository.confirm(groupId, debt.id));

  Future<void> reject(Debt debt) =>
      _mutate(() => _repository.reject(groupId, debt.id));

  Future<void> delete(Debt debt) =>
      _mutate(() => _repository.delete(groupId, debt.id));

  Future<void> refresh() async {
    state = AsyncData(await _repository.overview(groupId));
  }

  Future<void> _mutate(Future<void> Function() action) async {
    await action();
    await refresh();
  }
}

final debtsProvider = AsyncNotifierProvider.autoDispose
    .family<DebtsController, DebtOverview, String>(
      DebtsController.new,
      retry: (_, _) => null,
    );
