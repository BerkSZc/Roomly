import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/shopping_repository.dart';

/// Bir alanın alışveriş listesi. Değişikliklerden sonra liste sunucudan yeniden
/// okunur; böylece sıra ve diğer üyelerin değişiklikleri sunucuyla aynı kalır.
/// İşlem hatası (`ApiException`) çağırana iletilir, liste olduğu gibi kalır.
class ShoppingListController extends AsyncNotifier<List<ShoppingItem>> {
  ShoppingListController(this.groupId);

  final String groupId;

  ShoppingRepository get _repository => ref.read(shoppingRepositoryProvider);

  @override
  Future<List<ShoppingItem>> build() =>
      ref.watch(shoppingRepositoryProvider).list(groupId);

  Future<void> add(String name, String? quantity) =>
      _mutate(() => _repository.add(groupId, name, quantity));

  Future<void> toggleBought(ShoppingItem item) => _mutate(
    () => item.isBought
        ? _repository.unmarkBought(groupId, item.id)
        : _repository.markBought(groupId, item.id),
  );

  Future<void> delete(ShoppingItem item) =>
      _mutate(() => _repository.delete(groupId, item.id));

  Future<void> refresh() async {
    state = AsyncData(await _repository.list(groupId));
  }

  Future<void> _mutate(Future<void> Function() action) async {
    await action();
    await refresh();
  }
}

final shoppingListProvider = AsyncNotifierProvider.autoDispose
    .family<ShoppingListController, List<ShoppingItem>, String>(
      ShoppingListController.new,
      retry: (_, _) => null,
    );
