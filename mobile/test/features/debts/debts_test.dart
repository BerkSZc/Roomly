import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomly/core/errors/api_exception.dart';
import 'package:roomly/core/storage/token_storage.dart';
import 'package:roomly/features/debts/data/debts_repository.dart';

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

Future<void> _openDebts(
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
  GoRouter.of(tester.element(find.byType(NavigationBar))).go('/debts');
  await _settle(tester);
}

Map<String, dynamic> _person(String id, String name) => {
  'id': id,
  'displayName': name,
};

Map<String, dynamic> _debtJson({
  String id = 'd1',
  double amount = 150,
  String status = 'Open',
  String? settlementRequestedAt,
  String? settledAt,
  bool canConfirm = true,
  bool canDelete = true,
}) => {
  'id': id,
  'amount': amount,
  'description': 'Ortak market',
  'status': status,
  'debtor': _person('u2', 'Ece Yılmaz'),
  'creditor': _person('u1', 'Mehmet'),
  'createdBy': _person('u1', 'Mehmet'),
  'createdAt': '2026-12-09T10:00:00+00:00',
  'settlementRequestedAt': settlementRequestedAt,
  'settledAt': settledAt,
  'canRequestSettlement': false,
  'canConfirm': canConfirm,
  'canReject': false,
  'canDelete': canDelete,
};

Map<String, dynamic> _overviewJson() => {
  'members': [_person('u2', 'Ece Yılmaz')],
  'balances': [
    {'user': _person('u2', 'Ece Yılmaz'), 'net': 150.0},
  ],
  'debts': [_debtJson()],
};

DebtBalance _balance(String name, double net) => DebtBalance(
  user: DebtPerson(id: name, displayName: name),
  net: net,
);

/// Özeti sabit, listeyi çağrı sayan sahte repository.
class _FixedRepository implements DebtsRepository {
  _FixedRepository(this.debts, {this.balances = const [], this.overviewError});

  final List<Debt> debts;
  final List<DebtBalance> balances;
  final ApiException? overviewError;
  int overviewCalls = 0;

  @override
  Future<DebtOverview> overview(String groupId) async {
    overviewCalls++;
    if (overviewError != null) throw overviewError!;
    return DebtOverview(
      members: const [DebtPerson(id: 'u2', displayName: 'Ece Yılmaz')],
      balances: balances,
      debts: debts,
    );
  }

  @override
  Future<Debt> add(
    String groupId, {
    required String debtorUserId,
    required String creditorUserId,
    required double amount,
    required String description,
  }) => throw UnimplementedError();

  @override
  Future<Debt> requestSettlement(String groupId, String debtId) =>
      throw UnimplementedError();

  @override
  Future<Debt> confirm(String groupId, String debtId) =>
      throw UnimplementedError();

  @override
  Future<Debt> reject(String groupId, String debtId) =>
      throw UnimplementedError();

  @override
  Future<void> delete(String groupId, String debtId) =>
      throw UnimplementedError();
}

void main() {
  test('özet JSON u üyeler, bakiyeler ve borçlarla okunur DEBT-01', () {
    final overview = DebtOverview.fromJson(_overviewJson());

    expect(overview.members.single.displayName, 'Ece Yılmaz');
    expect(overview.balances.single.net, 150.0);
    expect(overview.totalOwedToMe, 150.0);
    expect(overview.totalIOwe, 0.0);
    final debt = overview.debts.single;
    expect(debt.description, 'Ortak market');
    expect(debt.status, DebtStatus.open);
    expect(debt.debtor.displayName, 'Ece Yılmaz');
    expect(debt.creditor.displayName, 'Mehmet');
    expect(debt.isSettled, isFalse);
    expect(debt.canConfirm, isTrue);
  });

  test('durum ve kapanmış borç JSON dan okunur DEBT-04 DEBT-05', () {
    final pending = Debt.fromJson(
      _debtJson(
        status: 'PendingConfirmation',
        settlementRequestedAt: '2026-12-09T12:00:00+00:00',
      ),
    );
    final settled = Debt.fromJson(
      _debtJson(
        status: 'Settled',
        settlementRequestedAt: '2026-12-09T12:00:00+00:00',
        settledAt: '2026-12-09T13:00:00+00:00',
        canConfirm: false,
        canDelete: false,
      ),
    );

    expect(pending.status, DebtStatus.pendingConfirmation);
    expect(pending.status.label, 'Onay bekliyor');
    expect(settled.isSettled, isTrue);
    expect(settled.settledAt, isNotNull);
  });

  test('sözleşme yolları DEBT-02 DEBT-04 DEBT-05 DEBT-06 DEBT-07', () async {
    final adapter = FakeAdapter((options) async {
      if (options.method == 'GET') return FakeResponse(200, _overviewJson());
      if (options.method == 'DELETE') return const FakeResponse(204, '');
      if (options.path.endsWith('/settle-request')) {
        return FakeResponse(
          200,
          _debtJson(
            status: 'PendingConfirmation',
            settlementRequestedAt: '2026-12-09T12:00:00+00:00',
          ),
        );
      }
      if (options.path.endsWith('/confirm')) {
        return FakeResponse(
          200,
          _debtJson(
            status: 'Settled',
            settlementRequestedAt: '2026-12-09T12:00:00+00:00',
            settledAt: '2026-12-09T13:00:00+00:00',
          ),
        );
      }
      if (options.path.endsWith('/reject')) {
        return FakeResponse(200, _debtJson());
      }
      return FakeResponse(201, _debtJson());
    });
    final repository = RemoteDebtsRepository(
      Dio(BaseOptions(baseUrl: 'http://test'))..httpClientAdapter = adapter,
    );

    await repository.overview('g1');
    await repository.add(
      'g1',
      debtorUserId: 'u2',
      creditorUserId: 'u1',
      amount: 150,
      description: 'Ortak market',
    );
    expect(
      (await repository.requestSettlement('g1', 'd1')).status,
      DebtStatus.pendingConfirmation,
    );
    expect((await repository.confirm('g1', 'd1')).isSettled, isTrue);
    expect((await repository.reject('g1', 'd1')).status, DebtStatus.open);
    await repository.delete('g1', 'd1');

    expect(adapter.requests.map((r) => '${r.method} ${r.path}'), [
      'GET /api/groups/g1/debts',
      'POST /api/groups/g1/debts',
      'POST /api/groups/g1/debts/d1/settle-request',
      'POST /api/groups/g1/debts/d1/confirm',
      'POST /api/groups/g1/debts/d1/reject',
      'DELETE /api/groups/g1/debts/d1',
    ]);
    expect(adapter.requests[1].data, {
      'debtorUserId': 'u2',
      'creditorUserId': 'u1',
      'amount': 150.0,
      'description': 'Ortak market',
    });
  });

  test('sunucu hatası kodla ApiException olur DEBT-07 DEBT-09', () async {
    final repository = RemoteDebtsRepository(
      Dio(BaseOptions(baseUrl: 'http://test'))
        ..httpClientAdapter = FakeAdapter(
          (_) async => const FakeResponse(409, {
            'code': 'DEBT_ALREADY_SETTLED',
            'title': 'Bu borç kapanmış; artık değiştirilemez.',
          }),
        ),
    );

    await expectLater(
      repository.delete('g1', 'd1'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.code, 'code', 'DEBT_ALREADY_SETTLED')
            .having((e) => e.status, 'status', 409),
      ),
    );
  });

  test('istemci doğrulaması sunucuyla aynı sınırları uygular DEBT-03', () {
    expect(validateDebtAmount('0'), isNotNull);
    expect(validateDebtAmount('abc'), isNotNull);
    expect(validateDebtAmount('1000000'), isNotNull);
    expect(validateDebtAmount('999.999,99'), isNull);
    expect(validateDebtAmount('0,01'), isNull);
    expect(validateDebtAmount('150,50'), isNull);
    expect(validateDebtDescription('  '), isNotNull);
    expect(validateDebtDescription('a' * 100), isNull);
    expect(validateDebtDescription('a' * 101), isNotNull);
  });

  test('tutar hem virgülle hem noktayla doğru okunur DEBT-03', () {
    expect(parseAmount('150,50'), 150.50);
    expect(parseAmount('150.50'), 150.50);
    expect(parseAmount('1.250,75'), 1250.75);
    expect(parseAmount('999.999,99'), 999999.99);
    expect(parseAmount('1250'), 1250.0);
    expect(parseAmount('1250,5'), 1250.5);
    expect(parseAmount('  150,50  '), 150.50);
    // Üçerli gruplar binlik ayıraçtır, ondalık değil.
    expect(parseAmount('1.250'), 1250.0);
    expect(parseAmount('1.000.000'), 1000000.0);
  });

  test('belirsiz ya da geçersiz tutar yanlış değere dönüşmez DEBT-03', () {
    for (final input in [
      '',
      '   ',
      'abc',
      '12a,5',
      '150,',
      '150.',
      ',50',
      '.50',
      '1.2.3',
      '12,3456',
      '0,005',
      '1.25,750',
      '1 250',
      '-150,50',
    ]) {
      expect(parseAmount(input), isNull, reason: 'girdi: "$input"');
      expect(validateDebtAmount(input), isNotNull, reason: 'girdi: "$input"');
    }
  });

  test('tutar Türkçe biçimde gösterilir DEBT-10', () {
    expect(formatAmount(1234.5), '1.234,50 ₺');
    expect(formatAmount(60.5), '60,50 ₺');
    expect(formatAmount(-75), '-75,00 ₺');
  });

  test('farklı kişilere olan borçlar birbirini mahsup etmez DEBT-08', () {
    final overview = DebtOverview(
      members: const [],
      balances: [_balance('Ece', 150), _balance('Ali', -150)],
      debts: const [],
    );

    expect(overview.totalOwedToMe, 150.0);
    expect(overview.totalIOwe, 150.0);
    expect(overview.isSettledUp, isFalse);
  });

  testWidgets('net durum, bakiye ve bölümler gösterilir DEBT-08 DEBT-10', (
    tester,
  ) async {
    await _openDebts(tester);

    expect(find.text('Borçlar'), findsWidgets);
    expect(find.text('Sana borçlu: 89,50 ₺'), findsOneWidget);
    expect(find.text('Ece Yılmaz sana 89,50 ₺ borçlu'), findsOneWidget);
    expect(find.text('Açık borçlar (2)'), findsOneWidget);
    expect(find.text('Ortak market alışverişi · 150,00 ₺'), findsOneWidget);
    expect(find.text('Ece Yılmaz → sen · Açık'), findsOneWidget);
    expect(find.text('sen → Ece Yılmaz · Onay bekliyor'), findsOneWidget);
  });

  testWidgets('özet kartı alacak ve borcu ayrı satırda gösterir DEBT-08', (
    tester,
  ) async {
    final repository = _FixedRepository(
      [],
      balances: [_balance('Ece', 150), _balance('Ali', -150)],
    );
    await _openDebts(
      tester,
      overrides: [debtsRepositoryProvider.overrideWithValue(repository)],
    );

    expect(find.text('Sana borçlu: 150,00 ₺'), findsOneWidget);
    expect(find.text('Senin borcun: 150,00 ₺'), findsOneWidget);
    expect(find.text('Hesabın temiz'), findsNothing);
    expect(find.text('Ece sana 150,00 ₺ borçlu'), findsOneWidget);
    expect(find.text('Ali kişisine 150,00 ₺ borcun var'), findsOneWidget);
  });

  testWidgets('borç eklenir, silinir ve onaylanır DEBT-02 DEBT-05 DEBT-07', (
    tester,
  ) async {
    await _openDebts(tester);

    await tester.tap(find.text('Borç ekle'));
    await _settle(tester);
    await tester.tap(find.text('EKLE'));
    await _settle(tester);
    expect(find.text('Tutarı 150,50 gibi yaz.'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tutar (₺)'),
      '200',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Açıklama'),
      'Elektrik',
    );
    await tester.tap(find.text('EKLE'));
    await _settle(tester);
    expect(find.text('Elektrik · 200,00 ₺'), findsOneWidget);
    expect(find.text('Açık borçlar (3)'), findsOneWidget);
    expect(find.text('Sana borçlu: 289,50 ₺'), findsOneWidget);

    await tester.tap(find.byTooltip('Elektrik sil'));
    await _settle(tester);
    await tester.tap(find.text('Vazgeç'));
    await _settle(tester);
    expect(find.text('Elektrik · 200,00 ₺'), findsOneWidget);
    await tester.tap(find.byTooltip('Elektrik sil'));
    await _settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
    await _settle(tester);
    expect(find.text('Elektrik · 200,00 ₺'), findsNothing);
    expect(find.text('Elektrik silindi.'), findsOneWidget);

    // Kalan açık borçlarda yalnızca alacaklı olduğum kayıt onaylanabilir.
    await tester.tap(find.text('Onayla'));
    await _settle(tester);
    expect(find.text('Kapanmış (1)'), findsOneWidget);
    expect(find.text('Açık borçlar (1)'), findsOneWidget);
    expect(find.text('Senin borcun: 60,50 ₺'), findsOneWidget);
  });

  testWidgets('ödedim bildirimi ve yetkili eylemler DEBT-04 DEBT-06', (
    tester,
  ) async {
    await _openDebts(tester);

    // Seed: "Taksi" borcunda demo kullanıcı borçlu ve bildirim beklemede.
    expect(find.text('Taksi · 60,50 ₺'), findsOneWidget);
    expect(find.text('Ödedim'), findsNothing, reason: 'bildirim zaten yapıldı');
    expect(find.text('Reddet'), findsNothing, reason: 'alacaklı Ece');

    await tester.tap(find.text('Borç ekle'));
    await _settle(tester);
    await tester.tap(find.text('Ben borçluyum'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tutar (₺)'),
      '40',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Açıklama'),
      'Pizza',
    );
    await tester.tap(find.text('EKLE'));
    await _settle(tester);
    expect(find.text('sen → Ece Yılmaz · Açık'), findsOneWidget);
    expect(find.text('Ödedim'), findsOneWidget);

    await tester.tap(find.text('Ödedim'));
    await _settle(tester);

    expect(find.text('sen → Ece Yılmaz · Onay bekliyor'), findsNWidgets(2));
    expect(find.text('Ödedim'), findsNothing);
    expect(find.text('Reddet'), findsNothing);
    expect(find.text('Sana borçlu: 49,50 ₺'), findsOneWidget);
  });

  testWidgets('boş listede özet ve ekleme korunur, hata gösterilir DEBT-10', (
    tester,
  ) async {
    final failing = _FixedRepository(
      [],
      overviewError: const ApiException(
        code: ApiException.network,
        message: 'Sunucuya ulaşılamadı. Bağlantını kontrol et.',
      ),
    );
    await _openDebts(
      tester,
      overrides: [debtsRepositoryProvider.overrideWithValue(failing)],
    );
    expect(
      find.text('Sunucuya ulaşılamadı. Bağlantını kontrol et.'),
      findsOneWidget,
    );
    expect(find.text('Tekrar dene'), findsOneWidget);

    final empty = _FixedRepository([]);
    await _openDebts(
      tester,
      overrides: [debtsRepositoryProvider.overrideWithValue(empty)],
    );
    expect(find.text('Net durumun'), findsOneWidget);
    expect(find.text('Hesabın temiz'), findsOneWidget);
    expect(find.text('Borç yok'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Borç ekle'), findsOneWidget);
  });
}
