import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_snack_bar.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/application/session_controller.dart';
import '../../expenses/data/money.dart';
import '../application/bill_providers.dart';
import '../data/bill_calendar.dart';
import '../data/bill_models.dart';
import 'amount_sheet.dart';
import 'bill_period_card.dart';

/// UC6 · Kira, aidat ve faturalar (spec 0009, BILL-11): ay seçici, payın ve dönem kartları.
class BillsScreen extends ConsumerStatefulWidget {
  const BillsScreen({super.key});

  @override
  ConsumerState<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends ConsumerState<BillsScreen> {
  final String _currentMonth = BillCalendar.monthKey(BillCalendar.today());
  late String _month = _currentMonth;
  final _busy = <String>{};

  Future<void> _run(String periodId, Future<void> Function() action) async {
    setState(() => _busy.add(periodId));
    try {
      await action();
    } on ApiException catch (error) {
      if (mounted) showAppSnackBar(context, error.message, isError: true);
      if (error.code == 'SPACE_NOT_FOUND') {
        await ref.read(sessionControllerProvider.notifier).restore();
      }
    } finally {
      if (mounted) setState(() => _busy.remove(periodId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final bills = ref.watch(billContextProvider);
    if (bills == null) return const SizedBox.shrink();
    final provider = billPeriodsProvider((bills.groupId, _month));
    final controller = ref.read(provider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: Text(bills.groupType == 'Yurt' ? 'Aidat' : 'Kira ve Faturalar'),
        actions: [
          if (bills.isAdmin)
            IconButton(
              tooltip: 'Faturaları yönet',
              icon: const Icon(Icons.tune),
              onPressed: () => context.go('/more/bills/manage'),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _MonthBar(
              month: _month,
              canGoForward: _month.compareTo(_currentMonth) < 0,
              onChanged: (m) => setState(() => _month = m),
            ),
            Expanded(
              child: ref
                  .watch(provider)
                  .when(
                    loading: () => const LoadingView(),
                    error: (error, _) => ErrorView(
                      message: error is ApiException
                          ? error.message
                          : 'Faturalar alınamadı.',
                      onRetry: () => ref.invalidate(provider),
                    ),
                    data: (periods) => periods.isEmpty
                        ? EmptyView(
                            icon: Icons.request_quote_outlined,
                            title: 'Bu ay fatura yok',
                            message: bills.isAdmin
                                ? 'Kira, fatura ya da aidatı bir kez tanımla, '
                                      'her ay kendiliğinden gelsin.'
                                : 'Yönetici fatura tanımladığında burada görünür.',
                            actionLabel: bills.isAdmin ? 'Fatura ekle' : null,
                            onAction: bills.isAdmin
                                ? () => context.go('/more/bills/new')
                                : null,
                          )
                        : RefreshIndicator(
                            onRefresh: controller.refresh,
                            child: ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.xl,
                              ),
                              children: [
                                _MyTotal(
                                  periods: periods,
                                  userId: bills.userId,
                                ),
                                for (final period in periods)
                                  BillPeriodCard(
                                    period: period,
                                    userId: bills.userId,
                                    busy: _busy.contains(period.id),
                                    onToggle: (payment) => _run(
                                      period.id,
                                      () => controller.togglePaid(
                                        period,
                                        payment,
                                      ),
                                    ),
                                    onEnterAmount: () => showAmountSheet(
                                      context,
                                      title: '${period.billName} tutarı',
                                      onSave: (kurus) =>
                                          controller.setAmount(period, kurus),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthBar extends StatelessWidget {
  const _MonthBar({
    required this.month,
    required this.canGoForward,
    required this.onChanged,
  });

  final String month;
  final bool canGoForward;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: 'Önceki ay',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => onChanged(BillCalendar.shiftMonth(month, -1)),
        ),
        Text(
          BillCalendar.monthLabel(month),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        IconButton(
          tooltip: 'Sonraki ay',
          icon: const Icon(Icons.chevron_right),
          onPressed: canGoForward
              ? () => onChanged(BillCalendar.shiftMonth(month, 1))
              : null,
        ),
      ],
    );
  }
}

/// Bu ay toplam payın ve kalanı.
class _MyTotal extends StatelessWidget {
  const _MyTotal({required this.periods, required this.userId});

  final List<BillPeriod> periods;
  final String userId;

  @override
  Widget build(BuildContext context) {
    final mine = [for (final p in periods) ?p.paymentOf(userId)];
    final total = mine.fold<int>(0, (s, p) => s + (p.shareKurus ?? 0));
    final remaining = mine
        .where((p) => !p.isPaid)
        .fold<int>(0, (s, p) => s + (p.shareKurus ?? 0));
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        0,
        AppSpacing.screen,
        AppSpacing.sm,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Senin payın', style: theme.textTheme.labelLarge),
                  Text(formatKurus(total), style: theme.textTheme.titleLarge),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('Kalan', style: theme.textTheme.labelLarge),
                Text(
                  formatKurus(remaining),
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: remaining == 0 ? null : theme.colorScheme.error,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
