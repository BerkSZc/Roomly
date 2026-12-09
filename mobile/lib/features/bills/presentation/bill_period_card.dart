import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_tokens.dart';
import '../../expenses/data/money.dart';
import '../data/bill_calendar.dart';
import '../data/bill_models.dart';
import 'bill_status_chip.dart';

/// Bir dönem kartı: başlık, kendi payın ve düğmesi, herkesin durumu (BILL-11).
class BillPeriodCard extends StatelessWidget {
  const BillPeriodCard({
    super.key,
    required this.period,
    required this.userId,
    required this.busy,
    required this.onToggle,
    required this.onEnterAmount,
  });

  final BillPeriod period;
  final String userId;
  final bool busy;
  final ValueChanged<BillPayment> onToggle;
  final VoidCallback onEnterAmount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mine = period.paymentOf(userId);
    final others = period.payments.where((p) => p.user.id != userId).toList();
    return Card(
      key: ValueKey('bill-period-${period.id}'),
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screen,
        vertical: AppSpacing.sm,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(period.billType.icon),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(period.billName, style: theme.textTheme.titleMedium),
                      Text(
                        _subtitle(),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (mine != null) BillStatusChip(mine.status),
              ],
            ),
            if (period.amountKurus == null) ...[
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: busy ? null : onEnterAmount,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Tutarı gir'),
              ),
            ] else if (mine != null) ...[
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Senin payın: ${formatKurus(mine.shareKurus ?? 0)}',
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                  _ToggleButton(
                    payment: mine,
                    busy: busy,
                    onPressed: () => onToggle(mine),
                    own: true,
                  ),
                ],
              ),
            ],
            if (others.isNotEmpty)
              Theme(
                data: theme.copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(
                    'Herkesin durumu (${period.paidCount}/'
                    '${period.payments.length} ödedi)',
                    style: theme.textTheme.bodyMedium,
                  ),
                  children: [
                    for (final p in others)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(p.user.displayName),
                        subtitle: p.shareKurus == null
                            ? null
                            : Text(formatKurus(p.shareKurus!)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            BillStatusChip(p.status),
                            if (p.canToggle && period.amountKurus != null)
                              _ToggleButton(
                                payment: p,
                                busy: busy,
                                onPressed: () => onToggle(p),
                                own: false,
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _subtitle() {
    final due = 'Son ödeme: ${BillCalendar.dayLabel(period.dueDate)}';
    final amount = period.amountKurus;
    if (amount == null) return '$due · Tutar girilmedi';
    final label = period.billType.perPerson ? 'Kişi başı' : 'Toplam';
    return '$due · $label ${formatKurus(amount)}';
  }
}

class _ToggleButton extends StatelessWidget {
  const _ToggleButton({
    required this.payment,
    required this.busy,
    required this.onPressed,
    required this.own,
  });

  final BillPayment payment;
  final bool busy;
  final VoidCallback onPressed;
  final bool own;

  @override
  Widget build(BuildContext context) {
    final name = payment.user.displayName;
    if (payment.isPaid) {
      return own
          ? TextButton(
              onPressed: busy ? null : onPressed,
              child: const Text('Geri al'),
            )
          : IconButton(
              tooltip: '$name işaretini geri al',
              icon: const Icon(Icons.undo),
              onPressed: busy ? null : onPressed,
            );
    }
    return own
        ? FilledButton(
            onPressed: busy ? null : onPressed,
            child: const Text('Ödedim'),
          )
        : IconButton(
            tooltip: '$name ödedi olarak işaretle',
            icon: const Icon(Icons.check_circle_outline),
            onPressed: busy ? null : onPressed,
          );
  }
}
