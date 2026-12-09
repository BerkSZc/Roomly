import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomly/core/errors/api_exception.dart';
import 'package:roomly/core/storage/token_storage.dart';
import 'package:roomly/features/rules/data/rules_repository.dart';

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

Future<void> _openRules(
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
  GoRouter.of(tester.element(find.byType(NavigationBar))).go('/more/rules');
  await _settle(tester);
}

Map<String, dynamic> _json({
  String status = 'Pending',
  bool? myVote,
  int? requiredYes = 3,
}) => {
  'id': 'r1',
  'text': "22:00'den sonra sessizlik",
  'proposedBy': {'id': 'u1', 'displayName': 'Ece'},
  'createdAt': '2026-12-09T10:00:00+00:00',
  'status': status,
  'decidedAt': status == 'Pending' ? null : '2026-12-09T12:00:00+00:00',
  'yesCount': 2,
  'noCount': 1,
  'requiredYes': requiredYes,
  'memberCount': 4,
  'myVote': myVote,
  'votes': [
    {
      'user': {'id': 'u1', 'displayName': 'Ece'},
      'approve': true,
      'votedAt': '2026-12-09T10:00:00+00:00',
    },
  ],
};

class _FixedRepository implements RulesRepository {
  _FixedRepository(this.rules, {this.listError});

  final List<RuleProposal> rules;
  final ApiException? listError;

  @override
  Future<List<RuleProposal>> list(String groupId) async {
    if (listError != null) throw listError!;
    return rules;
  }

  @override
  Future<RuleProposal> propose(String groupId, String text) =>
      throw UnimplementedError();

  @override
  Future<RuleProposal> vote(String groupId, String ruleId, bool approve) =>
      throw const ApiException(
        code: 'ALREADY_VOTED',
        message: 'Bu öneriye zaten oy verdin.',
        status: 409,
      );
}

void main() {
  test('öneri JSON u durum, sayılar ve kendi oyla okunur RULE-01', () {
    final rule = RuleProposal.fromJson(_json(myVote: false));

    expect(rule.status, RuleStatus.pending);
    expect(rule.proposedBy.displayName, 'Ece');
    expect((rule.yesCount, rule.noCount, rule.requiredYes), (2, 1, 3));
    expect(rule.myVote, isFalse);
    expect(rule.canVote, isFalse);
    expect(rule.votes.single.approve, isTrue);
    final decided = RuleProposal.fromJson(
      _json(status: 'Accepted', requiredYes: null),
    );
    expect(decided.status, RuleStatus.accepted);
    expect(decided.canVote, isFalse);
  });

  test('çoğunluk kuralı sunucuyla aynıdır RULE-04', () {
    expect(requiredYesFor(4), 3);
    expect(requiredYesFor(5), 3);
    expect(evaluateVotes(3, 0, 4), RuleStatus.accepted);
    expect(evaluateVotes(1, 2, 4), RuleStatus.rejected);
    expect(evaluateVotes(2, 1, 4), RuleStatus.pending);
    expect(evaluateVotes(1, 0, 1), RuleStatus.accepted);
  });

  test('sözleşme yolları RULE-02 RULE-03', () async {
    final adapter = FakeAdapter((options) async {
      if (options.method == 'GET') return FakeResponse(200, [_json()]);
      return FakeResponse(options.path.endsWith('/votes') ? 200 : 201, _json());
    });
    final repository = RemoteRulesRepository(
      Dio(BaseOptions(baseUrl: 'http://test'))..httpClientAdapter = adapter,
    );

    await repository.list('g1');
    await repository.propose('g1', 'Sessizlik');
    await repository.vote('g1', 'r1', false);

    expect(adapter.requests.map((r) => '${r.method} ${r.path}'), [
      'GET /api/groups/g1/rules',
      'POST /api/groups/g1/rules',
      'POST /api/groups/g1/rules/r1/votes',
    ]);
    expect(adapter.requests[1].data, {'text': 'Sessizlik'});
    expect(adapter.requests[2].data, {'approve': false});
  });

  test('çift oy ve sonuçlanmış öneri kodları RULE-05 RULE-06', () async {
    for (final code in ['ALREADY_VOTED', 'RULE_NOT_PENDING']) {
      final repository = RemoteRulesRepository(
        Dio(BaseOptions(baseUrl: 'http://test'))
          ..httpClientAdapter = FakeAdapter(
            (_) async => FakeResponse(409, {'code': code, 'title': 'Hata'}),
          ),
      );
      await expectLater(
        repository.vote('g1', 'r1', true),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', code)),
      );
    }
  });

  test('kural metni 1–200 karakter olmalı RULE-02', () {
    expect(validateRuleText('   '), isNotNull);
    expect(validateRuleText('a' * 200), isNull);
    expect(validateRuleText('a' * 201), isNotNull);
  });

  testWidgets('bölümler, durumlar ve gereken oy gösterilir RULE-09', (
    tester,
  ) async {
    await _openRules(tester);

    expect(find.text('Kurallar'), findsWidgets);
    expect(find.text('Oylamada (1)'), findsOneWidget);
    expect(find.text('Sonuçlananlar (2)'), findsOneWidget);
    expect(find.text("22:00'den sonra sessizlik"), findsOneWidget);
    expect(find.text('Kabul için 3 evet gerekli (4 üye)'), findsOneWidget);
    expect(find.text('Onayla'), findsOneWidget);

    // Sonuçlanan kartlar ListView'da ekranın altında kalır; tembel liste
    // onları ancak kaydırınca oluşturur. En yeni karar önce gelir, en altta
    // kabul edilen kural durur.
    await tester.scrollUntilVisible(find.text('Kabul edildi'), 200);
    expect(find.text('Kabul edildi'), findsOneWidget);
    expect(find.text('Reddedildi'), findsOneWidget);
  });

  testWidgets('onay çoğunluğu tamamlar, düğmeler kalkar RULE-04 RULE-09', (
    tester,
  ) async {
    await _openRules(tester);

    await tester.tap(find.text('Onayla'));
    await _settle(tester);

    expect(find.text('Öneri kabul edildi.'), findsOneWidget);
    expect(find.text('Oylamada (1)'), findsNothing);
    expect(find.text('Sonuçlananlar (3)'), findsOneWidget);
    expect(find.text('Onayla'), findsNothing);
    expect(find.text('Oyun: Evet'), findsOneWidget);
  });

  testWidgets('kural önerir, önerenin oyu evet sayılır RULE-02 RULE-09', (
    tester,
  ) async {
    await _openRules(tester);

    await tester.tap(find.text('Kural öner'));
    await _settle(tester);
    await tester.tap(find.text('ÖNER'));
    await _settle(tester);
    expect(find.text('Kural metni 1–200 karakter olmalı.'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Kural'),
      'Misafirler 23:00e kadar',
    );
    await tester.tap(find.text('ÖNER'));
    await _settle(tester);

    expect(find.text('Misafirler 23:00e kadar'), findsOneWidget);
    expect(find.text('Oylamada (2)'), findsOneWidget);
    expect(find.text('Öneren: Demo Kullanıcı'), findsOneWidget);
    expect(find.text('Oyun: Evet'), findsWidgets);
  });

  testWidgets('çift oy hatası gösterilir RULE-06', (tester) async {
    final repository = _FixedRepository([RuleProposal.fromJson(_json())]);
    await _openRules(
      tester,
      overrides: [rulesRepositoryProvider.overrideWithValue(repository)],
    );

    await tester.tap(find.text('Reddet'));
    await _settle(tester);

    expect(find.text('Bu öneriye zaten oy verdin.'), findsOneWidget);
  });

  testWidgets('boş liste ve hata durumları gösterilir RULE-09', (tester) async {
    await _openRules(
      tester,
      overrides: [
        rulesRepositoryProvider.overrideWithValue(
          _FixedRepository(
            [],
            listError: const ApiException(
              code: ApiException.network,
              message: 'Sunucuya ulaşılamadı. Bağlantını kontrol et.',
            ),
          ),
        ),
      ],
    );
    expect(
      find.text('Sunucuya ulaşılamadı. Bağlantını kontrol et.'),
      findsOneWidget,
    );
    expect(find.text('Tekrar dene'), findsOneWidget);

    await _openRules(
      tester,
      overrides: [
        rulesRepositoryProvider.overrideWithValue(_FixedRepository([])),
      ],
    );
    expect(find.text('Henüz kural yok'), findsOneWidget);
  });
}
