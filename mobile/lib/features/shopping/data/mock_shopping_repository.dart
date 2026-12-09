import '../../../core/auth/session.dart';
import '../../../core/errors/api_exception.dart';
import '../../auth/data/auth_repository.dart';
import 'shopping_models.dart';
import 'shopping_repository.dart';

/// `USE_MOCK=true` iken bellekte çalışan liste. Demo alanında örnek ürünler
/// hazır gelir.
class MockShoppingRepository implements ShoppingRepository {
  MockShoppingRepository(this._auth);
  final AuthRepository _auth;

  static const _roommate = ShoppingPerson(
    id: 'mock-user-roommate',
    displayName: 'Ece Yılmaz',
  );

  final _lists = <String, List<ShoppingItem>>{};
  int _nextId = 0;

  @override
  Future<List<ShoppingItem>> list(String groupId) async {
    final me = await _member(groupId);
    return [for (final item in _itemsOf(groupId)) _forUser(item, me)]
      ..sort(compareShoppingItems);
  }

  @override
  Future<ShoppingItem> add(
    String groupId,
    String name,
    String? quantity,
  ) async {
    final me = await _member(groupId);
    final trimmed = quantity?.trim();
    final item = ShoppingItem(
      id: 'mock-item-${++_nextId}',
      name: name.trim(),
      quantity: trimmed == null || trimmed.isEmpty ? null : trimmed,
      addedBy: _person(me),
      addedAt: DateTime.now().toUtc(),
      canDelete: true,
    );
    _itemsOf(groupId).add(item);
    return item;
  }

  @override
  Future<ShoppingItem> markBought(String groupId, String itemId) async {
    final me = await _member(groupId);
    final item = _find(groupId, itemId);
    if (item.isBought) return _forUser(item, me);
    return _replace(
      groupId,
      item.copyWith(
        boughtBy: () => _person(me),
        boughtAt: () => DateTime.now().toUtc(),
      ),
      me,
    );
  }

  @override
  Future<ShoppingItem> unmarkBought(String groupId, String itemId) async {
    final me = await _member(groupId);
    final item = _find(groupId, itemId);
    return _replace(
      groupId,
      item.copyWith(boughtBy: () => null, boughtAt: () => null),
      me,
    );
  }

  @override
  Future<void> delete(String groupId, String itemId) async {
    final me = await _member(groupId);
    final item = _forUser(_find(groupId, itemId), me);
    if (!item.canDelete) {
      throw const ApiException(
        code: 'SHOPPING_FORBIDDEN',
        message: 'Bu ürünü yalnızca ekleyen kişi ya da yönetici silebilir.',
        status: 403,
      );
    }
    _itemsOf(groupId).removeWhere((i) => i.id == itemId);
  }

  Future<CurrentUser> _member(String groupId) async {
    final me = await _auth.me();
    if (me.group?.id != groupId) {
      throw const ApiException(
        code: 'SPACE_NOT_FOUND',
        message: 'Yaşam alanı bulunamadı.',
        status: 404,
      );
    }
    return me;
  }

  List<ShoppingItem> _itemsOf(String groupId) =>
      _lists.putIfAbsent(groupId, () => _seed(groupId));

  ShoppingItem _find(String groupId, String itemId) {
    for (final item in _itemsOf(groupId)) {
      if (item.id == itemId) return item;
    }
    throw const ApiException(
      code: 'SHOPPING_ITEM_NOT_FOUND',
      message: 'Ürün bulunamadı.',
      status: 404,
    );
  }

  ShoppingItem _replace(String groupId, ShoppingItem item, CurrentUser me) {
    final items = _itemsOf(groupId);
    items[items.indexWhere((i) => i.id == item.id)] = item;
    return _forUser(item, me);
  }

  ShoppingItem _forUser(ShoppingItem item, CurrentUser me) => item.copyWith(
    canDelete: (me.group?.isAdmin ?? false) || item.addedBy.id == me.id,
  );

  static ShoppingPerson _person(CurrentUser user) =>
      ShoppingPerson(id: user.id, displayName: user.displayName);

  /// Yalnızca demo alanı örnek ürünlerle başlar.
  static List<ShoppingItem> _seed(String groupId) {
    if (groupId != MockAuthRepository.demoGroup.id) return [];
    final now = DateTime.now().toUtc();
    return [
      ShoppingItem(
        id: 'mock-item-seed-1',
        name: 'Süt',
        quantity: '2 litre',
        addedBy: _roommate,
        addedAt: now.subtract(const Duration(hours: 3)),
        canDelete: false,
      ),
      ShoppingItem(
        id: 'mock-item-seed-2',
        name: 'Ekmek',
        addedBy: _roommate,
        addedAt: now.subtract(const Duration(hours: 5)),
        boughtBy: _roommate,
        boughtAt: now.subtract(const Duration(hours: 1)),
        canDelete: false,
      ),
    ];
  }
}
