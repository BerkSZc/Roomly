import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomly/core/errors/api_exception.dart';
import 'package:roomly/core/storage/token_storage.dart';
import 'package:roomly/features/shopping/data/shopping_repository.dart';

import '../../support/fakes.dart';

InMemoryTokenStorage _demoSession() => InMemoryTokenStorage(
  const StoredTokens(
    accessToken: 'mock-access:demo@roomly.app',
    refreshToken: 'mock-refresh:demo@roomly.app',
  ),
);

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

Future<void> _openShopping(
  WidgetTester tester, {
  List overrides = const [],
}) async {
  // Aynı testte uygulama ikinci kez kurulduğunda eski ağaç önce sökülür;
  // yoksa yeni router'ın navigation shell GlobalKey'i eskisiyle çakışır.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    mockApp(storage: _demoSession(), overrides: overrides),
  );
  await _settle(tester);
  GoRouter.of(tester.element(find.byType(NavigationBar))).go('/more/shopping');
  await _settle(tester);
}

Map<String, dynamic> _json({
  String id = 'i1',
  Map<String, dynamic>? boughtBy,
  bool canDelete = true,
}) => {
  'id': id,
  'name': 'Süt',
  'quantity': '2 litre',
  'addedBy': {'id': 'u1', 'displayName': 'Başak'},
  'addedAt': '2026-12-09T10:00:00+00:00',
  'boughtBy': boughtBy,
  'boughtAt': boughtBy == null ? null : '2026-12-09T11:00:00+00:00',
  'canDelete': canDelete,
};

/// Listesi sabit, işlemleri kayıt altına alan sahte repository.
class _FixedRepository implements ShoppingRepository {
  _FixedRepository(this.items, {this.listError});

  final List<ShoppingItem> items;
  final ApiException? listError;
  int listCalls = 0;

  @override
  Future<List<ShoppingItem>> list(String groupId) async {
    listCalls++;
    if (listError != null) throw listError!;
    return items;
  }

  @override
  Future<ShoppingItem> add(String groupId, String name, String? quantity) =>
      throw UnimplementedError();

  @override
  Future<ShoppingItem> markBought(String groupId, String itemId) =>
      throw UnimplementedError();

  @override
  Future<ShoppingItem> unmarkBought(String groupId, String itemId) =>
      throw UnimplementedError();

  @override
  Future<void> delete(String groupId, String itemId) =>
      throw UnimplementedError();
}

void main() {
  test('ürün JSON u ekleyen ve alanla okunur SHOP-01', () {
    final item = ShoppingItem.fromJson(
      _json(boughtBy: {'id': 'u2', 'displayName': 'Ece'}, canDelete: false),
    );

    expect(item.name, 'Süt');
    expect(item.quantity, '2 litre');
    expect(item.addedBy.displayName, 'Başak');
    expect(item.boughtBy!.displayName, 'Ece');
    expect(item.isBought, isTrue);
    expect(item.canDelete, isFalse);
  });

  test('sözleşme yolları SHOP-02 SHOP-04 SHOP-05 SHOP-06', () async {
    final adapter = FakeAdapter((options) async {
      final path = options.path;
      if (options.method == 'GET') return FakeResponse(200, [_json()]);
      if (options.method == 'POST') return FakeResponse(201, _json());
      if (options.method == 'PUT') {
        return FakeResponse(
          200,
          _json(boughtBy: {'id': 'u1', 'displayName': 'Başak'}),
        );
      }
      if (path.endsWith('/bought')) return FakeResponse(200, _json());
      return const FakeResponse(204, '');
    });
    final repository = RemoteShoppingRepository(
      Dio(BaseOptions(baseUrl: 'http://test'))..httpClientAdapter = adapter,
    );

    await repository.list('g1');
    await repository.add('g1', 'Süt', '2 litre');
    expect((await repository.markBought('g1', 'i1')).isBought, isTrue);
    expect((await repository.unmarkBought('g1', 'i1')).isBought, isFalse);
    await repository.delete('g1', 'i1');

    expect(adapter.requests.map((r) => '${r.method} ${r.path}'), [
      'GET /api/groups/g1/shopping-items',
      'POST /api/groups/g1/shopping-items',
      'PUT /api/groups/g1/shopping-items/i1/bought',
      'DELETE /api/groups/g1/shopping-items/i1/bought',
      'DELETE /api/groups/g1/shopping-items/i1',
    ]);
    expect(adapter.requests[1].data, {'name': 'Süt', 'quantity': '2 litre'});
  });

  test('sunucu hatası kodla ApiException olur SHOP-06 SHOP-07', () async {
    final repository = RemoteShoppingRepository(
      Dio(BaseOptions(baseUrl: 'http://test'))
        ..httpClientAdapter = FakeAdapter(
          (_) async => const FakeResponse(403, {
            'code': 'SHOPPING_FORBIDDEN',
            'title': 'Bu ürünü yalnızca ekleyen kişi ya da yönetici silebilir.',
          }),
        ),
    );

    await expectLater(
      repository.delete('g1', 'i1'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.code, 'code', 'SHOPPING_FORBIDDEN')
            .having((e) => e.status, 'status', 403),
      ),
    );
  });

  test('istemci doğrulaması sunucuyla aynı sınırları uygular SHOP-03', () {
    expect(validateItemName('  '), isNotNull);
    expect(validateItemName('a' * 100), isNull);
    expect(validateItemName('a' * 101), isNotNull);
    expect(validateItemQuantity(null), isNull);
    expect(validateItemQuantity('b' * 50), isNull);
    expect(validateItemQuantity('b' * 51), isNotNull);
  });

  testWidgets('liste bölümleri, ekleyen ve alan kişiyi gösterir SHOP-08', (
    tester,
  ) async {
    await _openShopping(tester);

    expect(find.text('Alışveriş Listesi'), findsOneWidget);
    expect(find.text('Alınacaklar (1)'), findsOneWidget);
    expect(find.text('Alınanlar (1)'), findsOneWidget);
    expect(find.text('Süt · 2 litre'), findsOneWidget);
    expect(find.text('Ekleyen: Ece Yılmaz'), findsOneWidget);
    expect(find.text('Ekleyen: Ece Yılmaz\nAlan: Ece Yılmaz'), findsOneWidget);
  });

  testWidgets('ürün ekler, alındı işaretler, geri alır ve siler SHOP-08', (
    tester,
  ) async {
    await _openShopping(tester);

    await tester.tap(find.text('Ürün ekle'));
    await _settle(tester);
    await tester.tap(find.text('EKLE'));
    await _settle(tester);
    expect(find.text('Ürün adı 1–100 karakter olmalı.'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Ürün adı'),
      'Peynir',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Miktar (isteğe bağlı)'),
      '500 g',
    );
    await tester.tap(find.text('EKLE'));
    await _settle(tester);
    expect(find.text('Peynir · 500 g'), findsOneWidget);
    expect(find.text('Ekleyen: Demo Kullanıcı'), findsOneWidget);
    expect(find.text('Alınacaklar (2)'), findsOneWidget);

    await tester.tap(find.text('Peynir · 500 g'));
    await _settle(tester);
    expect(find.text('Alınanlar (2)'), findsOneWidget);
    expect(
      find.text('Ekleyen: Demo Kullanıcı\nAlan: Demo Kullanıcı'),
      findsOneWidget,
    );

    await tester.tap(find.text('Peynir · 500 g'));
    await _settle(tester);
    expect(find.text('Alınacaklar (2)'), findsOneWidget);

    await tester.tap(find.byTooltip('Peynir sil'));
    await _settle(tester);
    await tester.tap(find.text('Vazgeç'));
    await _settle(tester);
    expect(find.text('Peynir · 500 g'), findsOneWidget);
    await tester.tap(find.byTooltip('Peynir sil'));
    await _settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
    await _settle(tester);
    expect(find.text('Peynir · 500 g'), findsNothing);
    expect(find.text('Peynir silindi.'), findsOneWidget);
  });

  testWidgets('silme düğmesi yalnızca silebilene görünür SHOP-06', (
    tester,
  ) async {
    final repository = _FixedRepository([
      ShoppingItem.fromJson(_json(id: 'mine')),
      ShoppingItem.fromJson({
        ..._json(id: 'theirs', canDelete: false),
        'name': 'Ekmek',
        'quantity': null,
      }),
    ]);
    await _openShopping(
      tester,
      overrides: [shoppingRepositoryProvider.overrideWithValue(repository)],
    );

    expect(find.byTooltip('Süt sil'), findsOneWidget);
    expect(find.byTooltip('Ekmek sil'), findsNothing);
  });

  testWidgets('boş liste ve hata durumları gösterilir SHOP-08', (tester) async {
    final failing = _FixedRepository(
      [],
      listError: const ApiException(
        code: ApiException.network,
        message: 'Sunucuya ulaşılamadı. Bağlantını kontrol et.',
      ),
    );
    await _openShopping(
      tester,
      overrides: [shoppingRepositoryProvider.overrideWithValue(failing)],
    );
    expect(
      find.text('Sunucuya ulaşılamadı. Bağlantını kontrol et.'),
      findsOneWidget,
    );
    expect(find.text('Tekrar dene'), findsOneWidget);

    final empty = _FixedRepository([]);
    await _openShopping(
      tester,
      overrides: [shoppingRepositoryProvider.overrideWithValue(empty)],
    );
    expect(find.text('Liste boş'), findsOneWidget);
  });
}
