import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomly/core/auth/session.dart';
import 'package:roomly/core/errors/api_exception.dart';
import 'package:roomly/core/storage/token_storage.dart';
import 'package:roomly/features/auth/data/auth_repository.dart';
import 'package:roomly/features/bills/data/bill_calendar.dart';
import 'package:roomly/features/bills/data/bill_repository.dart';
import 'package:roomly/features/bills/data/mock_bill_repository.dart';
import 'package:roomly/features/bills/presentation/bills_dashboard_card.dart';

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

Future<void> _open(WidgetTester tester, String path) async {
  await tester.pumpWidget(mockApp(storage: _demoSession()));
  await _settle(tester);
  GoRouter.of(tester.element(find.byType(NavigationBar))).go(path);
  await _settle(tester);
}

Map<String, dynamic> _periodJson({
  String status = 'Pending',
  int? amount = 100000,
}) => {
  'id': 'p1',
  'bill': {'id': 'b1', 'name': 'Kira', 'type': 'Kira', 'perPerson': false},
  'month': '2026-12',
  'dueDate': '2026-12-05',
  'amountKurus': amount,
  'locked': status == 'Paid',
  'payments': [
    {
      'user': {'id': 'u1', 'displayName': 'Yusuf'},
      'shareKurus': amount == null ? null : amount ~/ 2,
      'status': status,
      'paidAt': status == 'Paid' ? '2026-12-03T09:00:00+00:00' : null,
      'markedBy': status == 'Paid'
          ? {'id': 'u1', 'displayName': 'Yusuf'}
          : null,
      'canToggle': true,
    },
  ],
};

/// Demo kullanıcısını ya da verilen kullanıcıyı döndüren sahte oturum.
class _FakeAuth implements AuthRepository {
  _FakeAuth(this.user);
  final CurrentUser user;

  @override
  Future<CurrentUser> me() async => user;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

const _member = CurrentUser(
  id: 'mock-user-ayse',
  displayName: 'Ayşe',
  email: 'ayse@roomly.app',
  group: GroupSummary(
    id: 'mock-group-1',
    name: 'Demo Ev',
    type: 'Ev',
    role: 'Member',
  ),
);

const _admin = CurrentUser(
  id: 'mock-user-demo',
  displayName: 'Demo Kullanıcı',
  email: 'demo@roomly.app',
  group: MockAuthRepository.demoGroup,
);

void main() {
  test('dönem JSON u pay ve durumla okunur BILL-08', () {
    final period = BillPeriod.fromJson(_periodJson(status: 'Paid'));

    expect(period.billType, BillType.kira);
    expect(period.dueDate, DateTime(2026, 12, 5));
    expect(period.locked, isTrue);
    expect(period.paymentOf('u1')!.status, BillPaymentStatus.paid);
    expect(period.paymentOf('u1')!.markedBy!.displayName, 'Yusuf');
    expect(period.paidCount, 1);
  });

  test('ev kira ve fatura, yurt yalnızca aidat seçer BILL-02', () {
    expect(BillType.allowedFor('Yurt'), [BillType.aidat]);
    expect(BillType.allowedFor('Ev'), contains(BillType.kira));
    expect(BillType.allowedFor('Ev'), isNot(contains(BillType.aidat)));
    expect(BillType.fromApi('Dogalgaz').label, 'Doğalgaz');
  });

  test('istemci doğrulaması sunucuyla aynı sınırları uygular BILL-01', () {
    expect(validateBillName(' '), isNotNull);
    expect(validateBillName('a' * 50), isNull);
    expect(validateBillName('a' * 51), isNotNull);
    expect(validateBillAmount('', required: false), isNull);
    expect(validateBillAmount('', required: true), isNotNull);
    expect(validateBillAmount('0', required: false), isNotNull);
    expect(validateBillAmount('847,50', required: true), isNull);
    expect(validateBillAmount('1000000,01', required: true), isNotNull);
  });

  test('sözleşme yolları BILL-03 BILL-06 BILL-07', () async {
    final adapter = FakeAdapter((options) async {
      if (options.path.endsWith('/bills') && options.method == 'GET') {
        return const FakeResponse(200, []);
      }
      if (options.path.endsWith('/periods')) {
        return FakeResponse(200, [_periodJson()]);
      }
      if (options.path.contains('/periods/')) {
        return FakeResponse(200, _periodJson());
      }
      if (options.method == 'DELETE') return const FakeResponse(204, '');
      return const FakeResponse(200, {
        'id': 'b1',
        'name': 'Kira',
        'type': 'Kira',
        'amountKurus': 100000,
        'dueDay': 5,
        'perPerson': false,
        'firstMonth': '2026-12',
      });
    });
    final repository = RemoteBillRepository(
      Dio(BaseOptions(baseUrl: 'http://test'))..httpClientAdapter = adapter,
    );
    const draft = BillDraft(
      name: 'Kira',
      type: BillType.kira,
      amountKurus: 100000,
      dueDay: 5,
    );

    await repository.list('g1');
    await repository.create('g1', draft);
    await repository.update('g1', 'b1', draft);
    await repository.delete('g1', 'b1');
    await repository.periods('g1', month: '2026-11');
    await repository.setAmount('g1', 'p1', 84750);
    await repository.markPaid('g1', 'p1', 'u1');
    await repository.unmarkPaid('g1', 'p1', 'u1');

    expect(adapter.requests.map((r) => '${r.method} ${r.uri.path}'), [
      'GET /api/groups/g1/bills',
      'POST /api/groups/g1/bills',
      'PUT /api/groups/g1/bills/b1',
      'DELETE /api/groups/g1/bills/b1',
      'GET /api/groups/g1/bills/periods',
      'PUT /api/groups/g1/bills/periods/p1/amount',
      'PUT /api/groups/g1/bills/periods/p1/payments/u1',
      'DELETE /api/groups/g1/bills/periods/p1/payments/u1',
    ]);
    expect(adapter.requests[1].data, {
      'name': 'Kira',
      'type': 'Kira',
      'amountKurus': 100000,
      'dueDay': 5,
    });
    expect(adapter.requests[4].queryParameters, {'month': '2026-11'});
    expect(adapter.requests[5].data, {'amountKurus': 84750});
  });

  test(
    'mock: pay bölünür, artık ilk kişiye, süre geçince gecikir BILL-05 BILL-08',
    () async {
      var today = DateTime(2026, 12, 10);
      final repository = MockBillRepository(
        _FakeAuth(_admin),
        today: () => today,
      );
      final kira = (await repository.periods('mock-group-1'))
          .firstWhere((p) => p.billType == BillType.kira);

      expect(kira.payments.map((p) => p.shareKurus), [500000, 500000, 500000]);
      expect(
        kira.paymentOf('mock-user-demo')!.status,
        BillPaymentStatus.overdue,
      );
      expect(kira.paymentOf('mock-user-ayse')!.status, BillPaymentStatus.paid);

      final elektrik = (await repository.periods('mock-group-1'))
          .firstWhere((p) => p.billType == BillType.elektrik);
      final entered = await repository.setAmount(
        'mock-group-1',
        elektrik.id,
        100,
      );
      expect(entered.payments.map((p) => p.shareKurus), [34, 33, 33]);
      expect(
        entered.paymentOf('mock-user-demo')!.status,
        BillPaymentStatus.pending,
      );

      today = DateTime(2026, 12, 21);
      final later = (await repository.periods('mock-group-1'))
          .firstWhere((p) => p.id == elektrik.id);
      expect(
        later.paymentOf('mock-user-can')!.status,
        BillPaymentStatus.overdue,
      );
    },
  );

  test(
    'mock: üye başkasını işaretleyemez ve tanım ekleyemez BILL-03 BILL-07',
    () async {
      final repository = MockBillRepository(_FakeAuth(_member));
      final kira = (await repository.periods('mock-group-1'))
          .firstWhere((p) => p.billType == BillType.kira);

      await expectLater(
        repository.markPaid('mock-group-1', kira.id, 'mock-user-can'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'BILL_FORBIDDEN'),
        ),
      );
      await expectLater(
        repository.create(
          'mock-group-1',
          const BillDraft(name: 'Su', type: BillType.su, dueDay: 5),
        ),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 403)),
      );
      final own = await repository.unmarkPaid(
        'mock-group-1',
        kira.id,
        'mock-user-ayse',
      );
      expect(own.paymentOf('mock-user-ayse')!.isPaid, isFalse);
    },
  );

  test('Ana Sayfa özeti en yakın ödenmemiş payı gösterir BILL-11', () {
    final unpaid = BillPeriod.fromJson(_periodJson());
    final paid = BillPeriod.fromJson(_periodJson(status: 'Paid'));

    expect(BillsDashboardCard.summarize([], 'u1'), 'Bu ay fatura yok');
    expect(
      BillsDashboardCard.summarize([paid], 'u1'),
      'Bu ayın tüm payları ödendi',
    );
    expect(
      BillsDashboardCard.summarize([unpaid], 'u1'),
      '1 ödenmemiş pay · Kira, 5 Aralık',
    );
    expect(BillCalendar.monthLabel('2026-12'), 'Aralık 2026');
    expect(
      BillCalendar.today(DateTime.utc(2026, 12, 31, 21)),
      DateTime(2027, 1, 1),
    );
  });

  testWidgets('dönem kartları, payım ve herkesin durumu görünür BILL-11', (
    tester,
  ) async {
    await _open(tester, '/more/bills');

    expect(find.text('Kira ve Faturalar'), findsOneWidget);
    expect(
      find.text(
        BillCalendar.monthLabel(BillCalendar.monthKey(BillCalendar.today())),
      ),
      findsOneWidget,
    );
    expect(find.text('Senin payın'), findsOneWidget);
    expect(find.text('Kira'), findsOneWidget);
    expect(find.text('Senin payın: 5.000,00 ₺'), findsOneWidget);
    expect(find.text('Herkesin durumu (1/3 ödedi)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Tutarı gir'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Tutarı gir'), findsOneWidget);
  });

  testWidgets('ödedim işaretler, geri alır ve tutar girer BILL-06 BILL-07', (
    tester,
  ) async {
    await _open(tester, '/more/bills');

    await tester.tap(find.text('Ödedim').first);
    await _settle(tester);
    expect(find.text('Geri al'), findsOneWidget);
    expect(find.text('Herkesin durumu (2/3 ödedi)'), findsOneWidget);

    await tester.tap(find.text('Geri al'));
    await _settle(tester);
    expect(find.text('Herkesin durumu (1/3 ödedi)'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Tutarı gir'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tutarı gir'));
    await _settle(tester);
    expect(find.text('Elektrik tutarı'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, '900');
    await tester.tap(find.text('KAYDET'));
    await _settle(tester);
    expect(find.text('Tutarı gir'), findsNothing);
    expect(find.text('Senin payın: 300,00 ₺'), findsOneWidget);
  });

  testWidgets(
    'yönetici faturaları yönetir, yeni fatura ekler BILL-01 BILL-03',
    (tester) async {
      await _open(tester, '/more/bills');

      await tester.tap(find.byTooltip('Faturaları yönet'));
      await _settle(tester);
      expect(find.text('Faturaları yönet'), findsOneWidget);
      expect(find.text('İnternet'), findsOneWidget);

      await tester.tap(find.text('Fatura ekle'));
      await _settle(tester);
      await tester.tap(find.text('KAYDET'));
      await _settle(tester);
      expect(
        find.text('Tutar gir.'),
        findsOneWidget,
        reason: 'kira tutarı zorunlu',
      );

      await tester.tap(find.byType(DropdownButtonFormField<BillType>));
      await _settle(tester);
      await tester.tap(find.text('Su').last);
      await _settle(tester);
      await tester.tap(find.text('KAYDET'));
      await _settle(tester);

      expect(find.text('Faturaları yönet'), findsOneWidget);
      expect(find.textContaining('Su · Her ayın 5. günü'), findsOneWidget);
    },
  );
}
