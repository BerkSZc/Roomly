import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_snack_bar.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/state_views.dart';
import '../application/expense_providers.dart';
import '../data/expense_models.dart';
import '../data/expense_repository.dart';
import 'expense_tile.dart';
import 'expenses_summary_card.dart';
import 'expense_ui.dart';

/// UC4 ana ekranı: koyu toplam özeti, grubun giderleri ve tek ana eylem olarak
/// "Gider Ekle" düğmesi (boş durumda ikinci bir düğme yok).
class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expenseContext = ref.watch(expenseContextProvider);
    if (expenseContext == null) return const Scaffold(body: LoadingView());
    final expenses = ref.watch(expenseListProvider(expenseContext.groupId));
    return Scaffold(
      appBar: AppBar(title: const Text('Giderler')),
      floatingActionButton: FloatingActionButton.extended(
        // Sekmeler aynı ağaçta durur; varsayılan hero etiketi çakışır.
        heroTag: null,
        onPressed: () => context.go('/expenses/new'),
        icon: const Icon(Icons.add),
        label: const Text('Gider Ekle'),
      ),
      body: expenses.when(
        loading: () => const LoadingView(),
        error: (error, _) => ErrorView(
          message: error is ApiException
              ? expenseErrorMessage(error)
              : 'Giderler yüklenemedi.',
          onRetry: () =>
              ref.invalidate(expenseListProvider(expenseContext.groupId)),
        ),
        data: (items) => items.isEmpty
            ? const EmptyView(
                icon: Icons.receipt_long_outlined,
                title: 'Henüz gider yok',
                message: 'Ortak bir harcamayı ekle, paylar otomatik bölünsün.',
                tip:
                    'Market, fatura ya da kira fark etmez: eşit, yüzde veya '
                    'tutar olarak böl, kuruş artığı ödeyene yazılsın.',
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.screen,
                  AppSpacing.screen,
                  96,
                ),
                itemCount: items.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return FadeSlideIn(
                      child: ExpensesSummaryCard(
                        expenses: items,
                        userId: expenseContext.userId,
                      ),
                    );
                  }
                  final expense = items[index - 1];
                  return FadeSlideIn(
                    index: index,
                    child: ExpenseTile(
                      expense: expense,
                      canModify: expenseContext.canModify(expense),
                      onEdit: () => context.go('/expenses/${expense.id}/edit'),
                      onDelete: () =>
                          _confirmDelete(context, ref, expenseContext, expense),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    ExpenseContext expenseContext,
    Expense expense,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Gideri sil'),
        content: Text('"${expense.description}" gideri silinecek.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref
          .read(expenseRepositoryProvider)
          .delete(expenseContext.groupId, expense.id);
      ref.invalidate(expenseListProvider(expenseContext.groupId));
      if (context.mounted) showAppSnackBar(context, 'Gider silindi.');
    } on ApiException catch (error) {
      ref.invalidate(expenseListProvider(expenseContext.groupId));
      if (context.mounted) {
        showAppSnackBar(context, expenseErrorMessage(error), isError: true);
      }
    }
  }
}
