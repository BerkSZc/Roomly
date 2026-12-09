import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/session.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/dio_provider.dart';
import '../../auth/application/session_controller.dart';
import 'expense_models.dart';
import 'mock_expense_repository.dart';
import 'remote_expense_repository.dart';

/// Gider uçları (UC4). Hatalar `ApiException` olarak atılır.
///
/// Yetki kuralı sunucuda da uygulanır: gideri yalnızca ekleyen kişi ya da Yönetici düzenler
/// veya siler; aksi halde `EXPENSE_FORBIDDEN` (403) döner.
abstract interface class ExpenseRepository {
  Future<List<ExpenseMember>> members(String groupId);

  /// En yeni gider başta.
  Future<List<Expense>> list(String groupId);

  Future<Expense> create(String groupId, ExpenseDraft draft);

  Future<Expense> update(String groupId, String expenseId, ExpenseDraft draft);

  Future<void> delete(String groupId, String expenseId);
}

final expenseRepositoryProvider = Provider<ExpenseRepository>((ref) {
  if (ref.watch(appConfigProvider).useMock) {
    return MockExpenseRepository(currentUser: () => _sessionUser(ref));
  }
  return RemoteExpenseRepository(ref.watch(dioProvider));
});

CurrentUser _sessionUser(Ref ref) {
  final session = ref.read(sessionControllerProvider);
  if (session is SessionAuthenticated) return session.user;
  throw StateError('Gider işlemleri için oturum gerekli.');
}
