import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/session.dart';
import '../../auth/application/session_controller.dart';
import '../data/expense_models.dart';
import '../data/expense_repository.dart';

/// Oturumdaki kullanıcı ve grubu (gider ekranlarının ihtiyacı kadar).
class ExpenseContext {
  const ExpenseContext({
    required this.groupId,
    required this.userId,
    required this.userName,
    required this.isAdmin,
  });

  final String groupId;
  final String userId;
  final String userName;
  final bool isAdmin;

  /// Gideri yalnızca ekleyen kişi ya da Yönetici düzenleyebilir / silebilir.
  bool canModify(Expense expense) =>
      canModifyExpense(expense: expense, userId: userId, isAdmin: isAdmin);
}

/// Grubu olan oturum yoksa `null` (router bu durumda zaten modül rotasına sokmaz).
final expenseContextProvider = Provider<ExpenseContext?>((ref) {
  final session = ref.watch(sessionControllerProvider);
  if (session is! SessionAuthenticated) return null;
  final group = session.user.group;
  if (group == null) return null;
  return ExpenseContext(
    groupId: group.id,
    userId: session.user.id,
    userName: session.user.displayName,
    isAdmin: group.isAdmin,
  );
});

final expenseListProvider = FutureProvider.autoDispose
    .family<List<Expense>, String>(
      (ref, groupId) => ref.watch(expenseRepositoryProvider).list(groupId),
      retry: (_, _) => null,
    );

final expenseMembersProvider = FutureProvider.autoDispose
    .family<List<ExpenseMember>, String>(
      (ref, groupId) => ref.watch(expenseRepositoryProvider).members(groupId),
      retry: (_, _) => null,
    );
