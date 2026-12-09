import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/session.dart';
import '../../auth/application/session_controller.dart';
import '../data/bill_repository.dart';

/// Oturumdaki kullanıcı ve alanı (UC6 ekranlarının ihtiyacı kadar).
class BillContext {
  const BillContext({
    required this.groupId,
    required this.groupType,
    required this.userId,
    required this.isAdmin,
  });

  final String groupId;

  /// `Ev` ya da `Yurt` (BILL-02).
  final String groupType;
  final String userId;
  final bool isAdmin;
}

final billContextProvider = Provider<BillContext?>((ref) {
  final session = ref.watch(sessionControllerProvider);
  if (session is! SessionAuthenticated) return null;
  final group = session.user.group;
  if (group == null) return null;
  return BillContext(
    groupId: group.id,
    groupType: group.type,
    userId: session.user.id,
    isAdmin: group.isAdmin,
  );
});

/// Bir ayın dönemleri: anahtar `(groupId, YYYY-MM)`. İşlemler dönen dönemi listede değiştirir.
class BillPeriodsController extends AsyncNotifier<List<BillPeriod>> {
  BillPeriodsController(this.key);

  final (String, String) key;

  BillRepository get _repository => ref.read(billRepositoryProvider);
  String get _groupId => key.$1;

  @override
  Future<List<BillPeriod>> build() =>
      ref.watch(billRepositoryProvider).periods(_groupId, month: key.$2);

  Future<void> setAmount(BillPeriod period, int kurus) =>
      _replace(_repository.setAmount(_groupId, period.id, kurus));

  Future<void> togglePaid(BillPeriod period, BillPayment payment) => _replace(
    payment.isPaid
        ? _repository.unmarkPaid(_groupId, period.id, payment.user.id)
        : _repository.markPaid(_groupId, period.id, payment.user.id),
  );

  Future<void> refresh() async {
    state = AsyncData(await _repository.periods(_groupId, month: key.$2));
  }

  Future<void> _replace(Future<BillPeriod> action) async {
    final updated = await action;
    final current = state.value ?? const [];
    state = AsyncData([
      for (final p in current) p.id == updated.id ? updated : p,
    ]);
  }
}

final billPeriodsProvider = AsyncNotifierProvider.autoDispose
    .family<BillPeriodsController, List<BillPeriod>, (String, String)>(
      BillPeriodsController.new,
      retry: (_, _) => null,
    );

/// Alanın aktif tanımları (yönetim ekranı).
class BillsController extends AsyncNotifier<List<Bill>> {
  BillsController(this.groupId);

  final String groupId;

  BillRepository get _repository => ref.read(billRepositoryProvider);

  @override
  Future<List<Bill>> build() => ref.watch(billRepositoryProvider).list(groupId);

  Future<void> delete(Bill bill) =>
      _mutate(() => _repository.delete(groupId, bill.id));

  Future<void> _mutate(Future<void> Function() action) async {
    final repository = _repository;
    await action();
    final list = await repository.list(groupId);
    if (!ref.mounted) return;
    state = AsyncData(list);
    // Tanım değişince açık dönem de değişebilir (BILL-09).
    ref.invalidate(billPeriodsProvider);
  }
}

/// Tanımı ekler ya da düzenler; listeler bir sonraki okumada yenilenir.
Future<void> saveBill(
  WidgetRef ref,
  String groupId,
  String? billId,
  BillDraft draft,
) async {
  final repository = ref.read(billRepositoryProvider);
  if (billId == null) {
    await repository.create(groupId, draft);
  } else {
    await repository.update(groupId, billId, draft);
  }
  ref
    ..invalidate(billsProvider)
    ..invalidate(billPeriodsProvider);
}

final billsProvider = AsyncNotifierProvider.autoDispose
    .family<BillsController, List<Bill>, String>(
      BillsController.new,
      retry: (_, _) => null,
    );
