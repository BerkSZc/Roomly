import '../../../core/auth/session.dart';
import '../../../core/errors/api_exception.dart';
import '../../auth/data/auth_repository.dart';
import 'bill_calendar.dart';
import 'bill_repository.dart';

/// `USE_MOCK=true` iken bellekte çalışan sahte backend. Sunucudaki kuralları uygular
/// (spec 0009): yönetici tanımlar, dönem ayda bir açılır, pay sahibi ya da yönetici işaretler.
class MockBillRepository implements BillRepository {
  MockBillRepository(this._auth, {DateTime Function()? today})
    : _today = today ?? BillCalendar.today;

  final AuthRepository _auth;
  final DateTime Function() _today;

  /// Demo alanındaki diğer üyeler (UC4 mock'uyla aynı kişiler).
  static const roommates = [
    BillPerson(id: 'mock-user-ayse', displayName: 'Ayşe'),
    BillPerson(id: 'mock-user-can', displayName: 'Can'),
  ];

  final _bills = <String, List<Bill>>{};
  final _periods = <String, List<_Period>>{};
  int _nextId = 0;

  @override
  Future<List<Bill>> list(String groupId) async {
    await _member(groupId);
    return [..._billsOf(groupId)]..sort((a, b) => a.dueDay - b.dueDay);
  }

  @override
  Future<Bill> create(String groupId, BillDraft draft) async {
    final me = await _admin(groupId);
    _checkType(me, draft.type);
    final today = _today();
    final first = today.day <= draft.dueDay
        ? DateTime(today.year, today.month)
        : DateTime(today.year, today.month + 1);
    final bill = _toBill('mock-bill-${++_nextId}', draft, first);
    _billsOf(groupId).add(bill);
    return bill;
  }

  @override
  Future<Bill> update(String groupId, String billId, BillDraft draft) async {
    final me = await _admin(groupId);
    final old = _findBill(groupId, billId);
    _checkType(me, draft.type);
    final bill = _toBill(
      billId,
      draft,
      BillCalendar.parseMonth(old.firstMonth),
    );
    final bills = _billsOf(groupId);
    bills[bills.indexOf(old)] = bill;
    final open = _openPeriod(groupId, billId);
    if (open != null && !open.locked) {
      open
        ..bill = bill
        ..amountKurus = bill.amountKurus
        ..dueDate = DateTime(open.dueDate.year, open.dueDate.month, bill.dueDay)
        ..applyShares();
    }
    return bill;
  }

  @override
  Future<void> delete(String groupId, String billId) async {
    await _admin(groupId);
    final bill = _findBill(groupId, billId);
    _billsOf(groupId).remove(bill);
    final open = _openPeriod(groupId, billId);
    if (open != null && !open.locked) _periodsOf(groupId).remove(open);
  }

  @override
  Future<List<BillPeriod>> periods(String groupId, {String? month}) async {
    final me = await _member(groupId);
    final current = BillCalendar.monthKey(_today());
    final target = month ?? current;
    if (target.compareTo(current) > 0) return [];
    if (target == current) _openMissing(groupId, me, current);
    final list = _periodsOf(groupId).where((p) => p.month == target).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return [for (final p in list) p.toModel(me, _today())];
  }

  @override
  Future<BillPeriod> setAmount(
    String groupId,
    String periodId,
    int kurus,
  ) async {
    final me = await _member(groupId);
    final period = _findPeriod(groupId, periodId);
    if (period.locked) {
      throw const ApiException(
        code: 'BILL_PERIOD_LOCKED',
        message: 'Ödeme yapılmış dönemin tutarı değiştirilemez.',
        status: 409,
      );
    }
    period
      ..amountKurus = kurus
      ..applyShares();
    return period.toModel(me, _today());
  }

  @override
  Future<BillPeriod> markPaid(String groupId, String periodId, String userId) =>
      _setPaid(groupId, periodId, userId, paid: true);

  @override
  Future<BillPeriod> unmarkPaid(
    String groupId,
    String periodId,
    String userId,
  ) => _setPaid(groupId, periodId, userId, paid: false);

  Future<BillPeriod> _setPaid(
    String groupId,
    String periodId,
    String userId, {
    required bool paid,
  }) async {
    final me = await _member(groupId);
    final period = _findPeriod(groupId, periodId);
    final share = period.shares.where((s) => s.person.id == userId).firstOrNull;
    if (share == null) {
      throw const ApiException(
        code: 'BILL_PAYMENT_NOT_FOUND',
        message: 'Bu kişinin bu dönemde payı yok.',
        status: 404,
      );
    }
    if (!_canToggle(me, userId)) {
      throw const ApiException(
        code: 'BILL_FORBIDDEN',
        message: 'Başkasının ödemesini yalnızca yönetici işaretleyebilir.',
        status: 403,
      );
    }
    if (paid && share.paidAt == null) {
      if (share.kurus == null) {
        throw const ApiException(
          code: 'BILL_AMOUNT_MISSING',
          message: 'Önce bu ayın tutarını girin.',
          status: 409,
        );
      }
      share
        ..paidAt = DateTime.now().toUtc()
        ..markedBy = _person(me);
    } else if (!paid) {
      share
        ..paidAt = null
        ..markedBy = null;
    }
    return period.toModel(me, _today());
  }

  void _openMissing(String groupId, CurrentUser me, String month) {
    final members = [_person(me), if (_isDemo(groupId)) ...roommates];
    for (final bill in _billsOf(groupId)) {
      if (bill.firstMonth.compareTo(month) > 0) continue;
      final exists = _periodsOf(groupId)
          .any((p) => p.bill.id == bill.id && p.month == month);
      if (exists) continue;
      final start = BillCalendar.parseMonth(month);
      final period = _Period(
        id: 'mock-period-${++_nextId}',
        bill: bill,
        month: month,
        dueDate: DateTime(start.year, start.month, bill.dueDay),
        amountKurus: bill.amountKurus,
        shares: [for (final m in members) _Share(m)],
      )..applyShares();
      // Demo: Ayşe kirasını ödemiş.
      if (_isDemo(groupId) && bill.type == BillType.kira) {
        period.shares[1]
          ..paidAt = DateTime.now().toUtc()
          ..markedBy = roommates[0];
      }
      _periodsOf(groupId).add(period);
    }
  }

  static bool _canToggle(CurrentUser me, String payerId) =>
      (me.group?.isAdmin ?? false) || me.id == payerId;

  void _checkType(CurrentUser me, BillType type) {
    if (!BillType.allowedFor(me.group!.type).contains(type)) {
      throw const ApiException(
        code: 'BILL_TYPE_NOT_ALLOWED',
        message: 'Bu fatura türü bu yaşam alanı için kullanılamaz.',
        status: 400,
      );
    }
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

  Future<CurrentUser> _admin(String groupId) async {
    final me = await _member(groupId);
    if (!me.group!.isAdmin) {
      throw const ApiException(
        code: 'BILL_FORBIDDEN',
        message: 'Faturaları yalnızca yönetici ekleyip düzenleyebilir.',
        status: 403,
      );
    }
    return me;
  }

  bool _isDemo(String groupId) => groupId == MockAuthRepository.demoGroup.id;

  List<Bill> _billsOf(String groupId) =>
      _bills.putIfAbsent(groupId, () => _isDemo(groupId) ? _seed() : []);

  List<_Period> _periodsOf(String groupId) =>
      _periods.putIfAbsent(groupId, () => []);

  _Period? _openPeriod(String groupId, String billId) {
    final current = BillCalendar.monthKey(_today());
    return _periodsOf(groupId)
        .where((p) => p.bill.id == billId && p.month == current)
        .firstOrNull;
  }

  Bill _findBill(String groupId, String billId) {
    for (final bill in _billsOf(groupId)) {
      if (bill.id == billId) return bill;
    }
    throw const ApiException(
      code: 'BILL_NOT_FOUND',
      message: 'Fatura bulunamadı.',
      status: 404,
    );
  }

  _Period _findPeriod(String groupId, String periodId) {
    for (final period in _periodsOf(groupId)) {
      if (period.id == periodId) return period;
    }
    throw const ApiException(
      code: 'BILL_PERIOD_NOT_FOUND',
      message: 'Fatura dönemi bulunamadı.',
      status: 404,
    );
  }

  static Bill _toBill(String id, BillDraft draft, DateTime firstMonth) => Bill(
    id: id,
    name: draft.name.trim(),
    type: draft.type,
    amountKurus: draft.amountKurus,
    dueDay: draft.dueDay,
    firstMonth: BillCalendar.monthKey(firstMonth),
  );

  static BillPerson _person(CurrentUser user) =>
      BillPerson(id: user.id, displayName: user.displayName);

  /// Demo alanı: kira, internet ve tutarı her ay girilen elektrik.
  List<Bill> _seed() {
    final month = BillCalendar.monthKey(_today());
    return [
      Bill(
        id: 'mock-bill-kira',
        name: 'Kira',
        type: BillType.kira,
        amountKurus: 1500000,
        dueDay: 5,
        firstMonth: month,
      ),
      Bill(
        id: 'mock-bill-internet',
        name: 'İnternet',
        type: BillType.internet,
        amountKurus: 45000,
        dueDay: 12,
        firstMonth: month,
      ),
      Bill(
        id: 'mock-bill-elektrik',
        name: 'Elektrik',
        type: BillType.elektrik,
        dueDay: 20,
        firstMonth: month,
      ),
    ];
  }
}

class _Share {
  _Share(this.person);

  final BillPerson person;
  int? kurus;
  DateTime? paidAt;
  BillPerson? markedBy;
}

class _Period {
  _Period({
    required this.id,
    required this.bill,
    required this.month,
    required this.dueDate,
    required this.shares,
    this.amountKurus,
  });

  final String id;
  Bill bill;
  final String month;
  DateTime dueDate;
  int? amountKurus;
  final List<_Share> shares;

  bool get locked => shares.any((s) => s.paidAt != null);

  /// BILL-05: aidat kişi başı; diğerleri eşit, kuruş artığı ilk kişilere.
  void applyShares() {
    final amount = amountKurus;
    final count = shares.length;
    for (var i = 0; i < count; i++) {
      shares[i].kurus = amount == null
          ? null
          : bill.type.perPerson
          ? amount
          : amount ~/ count + (i < amount % count ? 1 : 0);
    }
  }

  BillPeriod toModel(CurrentUser me, DateTime today) => BillPeriod(
    id: id,
    billId: bill.id,
    billName: bill.name,
    billType: bill.type,
    month: month,
    dueDate: dueDate,
    amountKurus: amountKurus,
    locked: locked,
    payments: [
      for (final s in shares)
        BillPayment(
          user: s.person,
          shareKurus: s.kurus,
          status: s.paidAt != null
              ? BillPaymentStatus.paid
              : today.isAfter(dueDate)
              ? BillPaymentStatus.overdue
              : BillPaymentStatus.pending,
          paidAt: s.paidAt,
          markedBy: s.markedBy,
          canToggle: MockBillRepository._canToggle(me, s.person.id),
        ),
    ],
  );
}
