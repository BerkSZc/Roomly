import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/network/dio_provider.dart';
import '../../auth/data/auth_repository.dart';
import 'mock_shopping_repository.dart';
import 'shopping_models.dart';

export 'shopping_models.dart';

/// `/api/groups/{groupId}/shopping-items` (spec 0007).
abstract interface class ShoppingRepository {
  Future<List<ShoppingItem>> list(String groupId);
  Future<ShoppingItem> add(String groupId, String name, String? quantity);
  Future<ShoppingItem> markBought(String groupId, String itemId);
  Future<ShoppingItem> unmarkBought(String groupId, String itemId);
  Future<void> delete(String groupId, String itemId);
}

class RemoteShoppingRepository implements ShoppingRepository {
  RemoteShoppingRepository(this._dio);
  final Dio _dio;

  String _items(String groupId) => '/api/groups/$groupId/shopping-items';
  String _item(String groupId, String itemId) => '${_items(groupId)}/$itemId';

  @override
  Future<List<ShoppingItem>> list(String groupId) => _call(() async {
    final response = await _dio.get<List<dynamic>>(_items(groupId));
    return [
      for (final json in response.data!)
        ShoppingItem.fromJson(json as Map<String, dynamic>),
    ];
  });

  @override
  Future<ShoppingItem> add(String groupId, String name, String? quantity) =>
      _call(() async {
        final response = await _dio.post<Map<String, dynamic>>(
          _items(groupId),
          data: {'name': name, 'quantity': quantity},
        );
        return ShoppingItem.fromJson(response.data!);
      });

  @override
  Future<ShoppingItem> markBought(String groupId, String itemId) =>
      _call(() async {
        final response = await _dio.put<Map<String, dynamic>>(
          '${_item(groupId, itemId)}/bought',
        );
        return ShoppingItem.fromJson(response.data!);
      });

  @override
  Future<ShoppingItem> unmarkBought(String groupId, String itemId) =>
      _call(() async {
        final response = await _dio.delete<Map<String, dynamic>>(
          '${_item(groupId, itemId)}/bought',
        );
        return ShoppingItem.fromJson(response.data!);
      });

  @override
  Future<void> delete(String groupId, String itemId) =>
      _call(() => _dio.delete<void>(_item(groupId, itemId)));

  Future<T> _call<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}

final shoppingRepositoryProvider = Provider<ShoppingRepository>((ref) {
  return ref.watch(appConfigProvider).useMock
      ? MockShoppingRepository(ref.watch(authRepositoryProvider))
      : RemoteShoppingRepository(ref.watch(dioProvider));
});
