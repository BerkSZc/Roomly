import '../../../core/auth/session.dart';
import '../../../core/errors/api_exception.dart';
import '../../auth/data/auth_repository.dart';
import 'debt_models.dart';
import 'debts_repository.dart';

/// `USE_MOCK=true` iken bellekte çalışan borç listesi. Demo alanında örnek
/// borçlar hazır gelir; kurallar backend'dekiyle aynı (spec 0009).
class MockDebtsRepository implements DebtsRepository {
  MockDebtsRepository(this._auth);
  final AuthRepository _auth;

  static const roommate = DebtPerson(
    id: 'mock-user-roommate',
    displayName: 'Ece Yılmaz',
  );

  final _rows = <String, List<_Row>>{};
  int _nextId = 0;

  @override
  Future<DebtOverview> overview(String groupId) async {
    final me = await _member(groupId);
    final debts = [for (final row in _rowsOf(groupId)) row.toDebt(me)]
      ..sort(compareDebts);
    return DebtOverview(
      members: groupId == MockAuthRepository.demoGroup.id
          ? const [roommate]
          : const [],
      balances: _balances(debts, me.id),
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
  }) async {
    final me = await _member(groupId);
    final person = DebtPerson(id: me.id, displayName: me.displayName);
    final other = debtorUserId == me.id ? creditorUserId : debtorUserId;
    if (debtorUserId != me.id && creditorUserId != me.id) {
      throw const ApiException(
        code: 'DEBT_FORBIDDEN',
        message: 'Bu işlem için yetkin yok.',
        status: 403,
      );
    }
    if (other != roommate.id) {
      throw const ApiException(
        code: 'DEBT_PARTY_NOT_MEMBER',
        message: 'Seçilen kişi bu yaşam alanının üyesi değil.',
        status: 400,
      );
    }
    final row = _Row(
      id: 'mock-debt-${++_nextId}',
      amount: amount,
      description: description.trim(),
      debtor: debtorUserId == me.id ? person : roommate,
      creditor: creditorUserId == me.id ? person : roommate,
      createdBy: person,
      createdAt: DateTime.now().toUtc(),
    );
    _rowsOf(groupId).add(row);
    return row.toDebt(me);
  }

  @override
  Future<Debt> requestSettlement(String groupId, String debtId) =>
      _update(groupId, debtId, (row, me) {
        _require(row.toDebt(me).canRequestSettlement);
        row.settlementRequestedAt ??= DateTime.now().toUtc();
      });

  @override
  Future<Debt> confirm(String groupId, String debtId) =>
      _update(groupId, debtId, (row, me) {
        _require(row.toDebt(me).canConfirm);
        row.settledAt ??= DateTime.now().toUtc();
      });

  @override
  Future<Debt> reject(String groupId, String debtId) =>
      _update(groupId, debtId, (row, me) {
        _require(row.toDebt(me).canReject);
        row.settlementRequestedAt = null;
      });

  @override
  Future<void> delete(String groupId, String debtId) async {
    final me = await _member(groupId);
    final row = _find(groupId, debtId);
    _require(row.toDebt(me).canDelete);
    _rowsOf(groupId).removeWhere((r) => r.id == debtId);
  }

  Future<Debt> _update(
    String groupId,
    String debtId,
    void Function(_Row row, CurrentUser me) change,
  ) async {
    final me = await _member(groupId);
    final row = _find(groupId, debtId);
    change(row, me);
    return row.toDebt(me);
  }

  static void _require(bool allowed) {
    if (!allowed) {
      throw const ApiException(
        code: 'DEBT_FORBIDDEN',
        message: 'Bu işlem için yetkin yok.',
        status: 403,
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

  List<_Row> _rowsOf(String groupId) =>
      _rows.putIfAbsent(groupId, () => _seed(groupId));

  _Row _find(String groupId, String debtId) {
    for (final row in _rowsOf(groupId)) {
      if (row.id == debtId) return row;
    }
    throw const ApiException(
      code: 'DEBT_NOT_FOUND',
      message: 'Borç kaydı bulunamadı.',
      status: 404,
    );
  }

  /// Kapanmamış borçlardan kişi başına net bakiye (DEBT-08).
  static List<DebtBalance> _balances(List<Debt> debts, String userId) {
    final nets = <String, (DebtPerson, double)>{};
    for (final debt in debts.where((d) => !d.isSettled)) {
      final isCreditor = debt.creditor.id == userId;
      final other = isCreditor ? debt.debtor : debt.creditor;
      if (debt.debtor.id != userId && debt.creditor.id != userId) continue;
      final current = nets[other.id]?.$2 ?? 0;
      nets[other.id] = (
        other,
        current + (isCreditor ? debt.amount : -debt.amount),
      );
    }
    return [
      for (final entry in nets.values)
        if (entry.$2 != 0) DebtBalance(user: entry.$1, net: entry.$2),
    ]..sort((a, b) => b.net.compareTo(a.net));
  }

  /// Yalnızca demo alanı örnek borçlarla başlar.
  static List<_Row> _seed(String groupId) {
    if (groupId != MockAuthRepository.demoGroup.id) return [];
    const me = DebtPerson(id: 'mock-user-demo', displayName: 'Demo Kullanıcı');
    final now = DateTime.now().toUtc();
    return [
      _Row(
        id: 'mock-debt-seed-1',
        amount: 150,
        description: 'Ortak market alışverişi',
        debtor: roommate,
        creditor: me,
        createdBy: me,
        createdAt: now.subtract(const Duration(days: 2)),
      ),
      _Row(
        id: 'mock-debt-seed-2',
        amount: 60.5,
        description: 'Taksi',
        debtor: me,
        creditor: roommate,
        createdBy: roommate,
        createdAt: now.subtract(const Duration(days: 1)),
        settlementRequestedAt: now.subtract(const Duration(hours: 2)),
      ),
    ];
  }
}

/// Mock deposundaki değiştirilebilir satır; [toDebt] kuralları uygular.
class _Row {
  _Row({
    required this.id,
    required this.amount,
    required this.description,
    required this.debtor,
    required this.creditor,
    required this.createdBy,
    required this.createdAt,
    this.settlementRequestedAt,
    this.settledAt,
  });

  final String id;
  final double amount;
  final String description;
  final DebtPerson debtor;
  final DebtPerson creditor;
  final DebtPerson createdBy;
  final DateTime createdAt;
  DateTime? settlementRequestedAt;
  DateTime? settledAt;

  Debt toDebt(CurrentUser me) {
    final status = settledAt != null
        ? DebtStatus.settled
        : settlementRequestedAt != null
        ? DebtStatus.pendingConfirmation
        : DebtStatus.open;
    final isAdmin = me.group?.isAdmin ?? false;
    return Debt(
      id: id,
      amount: amount,
      description: description,
      status: status,
      debtor: debtor,
      creditor: creditor,
      createdBy: createdBy,
      createdAt: createdAt,
      settlementRequestedAt: settlementRequestedAt,
      settledAt: settledAt,
      canRequestSettlement: status == DebtStatus.open && debtor.id == me.id,
      canConfirm: status != DebtStatus.settled && creditor.id == me.id,
      canReject:
          status == DebtStatus.pendingConfirmation && creditor.id == me.id,
      canDelete:
          status != DebtStatus.settled && (createdBy.id == me.id || isAdmin),
    );
  }
}
