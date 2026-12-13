import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/widgets/app_snack_bar.dart';
import '../../../core/widgets/state_views.dart';
import '../../expenses/data/money.dart';
import '../application/bill_providers.dart';
import '../data/bill_models.dart';

/// Yöneticinin tanım listesi: ekle, düzenle, sil (BILL-03, BILL-11).
class BillsManageScreen extends ConsumerWidget {
  const BillsManageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bills = ref.watch(billContextProvider);
    if (bills == null) return const SizedBox.shrink();
    final provider = billsProvider(bills.groupId);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Faturaları yönet'),
        leading: BackButton(onPressed: () => context.go('/more/bills')),
      ),
      floatingActionButton: bills.isAdmin
          ? FloatingActionButton.extended(
              // Sekmeler aynı ağaçta durur; varsayılan hero etiketi çakışır.
              heroTag: null,
              onPressed: () => context.go('/more/bills/new'),
              icon: const Icon(Icons.add),
              label: const Text('Fatura ekle'),
            )
          : null,
      body: SafeArea(
        child: !bills.isAdmin
            ? const EmptyView(
                icon: Icons.lock_outline,
                title: 'Yalnızca yönetici',
                message: 'Faturaları yalnızca yönetici ekleyip düzenleyebilir.',
              )
            : ref
                  .watch(provider)
                  .when(
                    loading: () => const LoadingView(),
                    error: (error, _) => ErrorView(
                      message: error is ApiException
                          ? error.message
                          : 'Faturalar alınamadı.',
                      onRetry: () => ref.invalidate(provider),
                    ),
                    data: (list) => list.isEmpty
                        ? EmptyView(
                            icon: Icons.request_quote_outlined,
                            title: 'Henüz fatura yok',
                            message: bills.groupType == 'Yurt'
                                ? 'Yurt aidatını ekle.'
                                : 'Kira ve faturaları ekle.',
                            actionLabel: 'Fatura ekle',
                            onAction: () => context.go('/more/bills/new'),
                          )
                        : ListView(
                            padding: const EdgeInsets.only(bottom: 96),
                            children: [
                              for (final bill in list)
                                ListTile(
                                  leading: Icon(bill.type.icon),
                                  title: Text(bill.name),
                                  subtitle: Text(_describe(bill)),
                                  onTap: () =>
                                      context.go('/more/bills/${bill.id}/edit'),
                                  trailing: IconButton(
                                    tooltip: '${bill.name} sil',
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () =>
                                        _confirmDelete(context, ref, bill),
                                  ),
                                ),
                            ],
                          ),
                  ),
      ),
    );
  }

  static String _describe(Bill bill) {
    final amount = bill.amountKurus == null
        ? 'Tutar her ay girilir'
        : '${formatKurus(bill.amountKurus!)}'
              '${bill.type.perPerson ? ' kişi başı' : ''}';
    return '${bill.type.label} · Her ayın ${bill.dueDay}. günü · $amount';
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Bill bill,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Faturayı sil'),
        content: Text(
          '"${bill.name}" için yeni ay açılmayacak. Geçmiş ödemeler kalır.',
        ),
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
    final groupId = ref.read(billContextProvider)!.groupId;
    try {
      await ref.read(billsProvider(groupId).notifier).delete(bill);
      if (context.mounted) showAppSnackBar(context, '${bill.name} silindi.');
    } on ApiException catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, error.message, isError: true);
      }
    }
  }
}
