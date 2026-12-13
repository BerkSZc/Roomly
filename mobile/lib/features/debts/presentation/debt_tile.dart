import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/roomly_surfaces.dart';
import '../data/debt_models.dart';

/// Tek borç satırı: açıklama, tutar, yön, durum ve yetkili olduğun eylemler
/// (DEBT-10).
class DebtTile extends StatelessWidget {
  const DebtTile({
    super.key,
    required this.debt,
    required this.currentUserId,
    required this.busy,
    required this.onRequestSettlement,
    required this.onConfirm,
    required this.onReject,
    required this.onDelete,
  });

  final Debt debt;
  final String currentUserId;
  final bool busy;
  final VoidCallback onRequestSettlement;
  final VoidCallback onConfirm;
  final VoidCallback onReject;
  final VoidCallback onDelete;

  /// "Ece Yılmaz → sen" (sen alacaklıysan) ya da "sen → Ece Yılmaz".
  String get _direction {
    final debtor = debt.debtor.id == currentUserId
        ? 'sen'
        : debt.debtor.displayName;
    final creditor = debt.creditor.id == currentUserId
        ? 'sen'
        : debt.creditor.displayName;
    return '$debtor → $creditor';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final iAmCreditor = debt.creditor.id == currentUserId;
    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screen,
        vertical: 3,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.only(
          left: AppSpacing.lg,
          right: AppSpacing.sm,
        ),
        leading: IconBadge(
          icon: debt.isSettled
              ? Icons.check_rounded
              : iAmCreditor
              ? Icons.south_west_rounded
              : Icons.north_east_rounded,
          tone: debt.isSettled
              ? BadgeTone.soft
              : iAmCreditor
              ? BadgeTone.lime
              : BadgeTone.dark,
          size: 38,
        ),
        title: Text(
          '${debt.description} · ${formatAmount(debt.amount)}',
          style: debt.isSettled
              ? theme.textTheme.bodyLarge?.copyWith(
                  decoration: TextDecoration.lineThrough,
                  color: theme.colorScheme.onSurfaceVariant,
                )
              : null,
        ),
        subtitle: Text('$_direction · ${debt.status.label}'),
        trailing: busy
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (debt.canRequestSettlement)
                    TextButton(
                      onPressed: onRequestSettlement,
                      child: const Text('Ödedim'),
                    ),
                  if (debt.canConfirm)
                    TextButton(
                      onPressed: onConfirm,
                      child: const Text('Onayla'),
                    ),
                  if (debt.canReject)
                    TextButton(
                      onPressed: onReject,
                      child: const Text('Reddet'),
                    ),
                  if (debt.canDelete)
                    IconButton(
                      tooltip: '${debt.description} sil',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: onDelete,
                    ),
                ],
              ),
      ),
    );
  }
}
