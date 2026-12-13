import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/roomly_surfaces.dart';
import '../data/expense_models.dart';
import '../data/money.dart';
import 'expense_ui.dart';

/// Listedeki tek gider. Dokununca paylar açılır; düzenle / sil yalnızca yetkiliye görünür.
class ExpenseTile extends StatelessWidget {
  const ExpenseTile({
    super.key,
    required this.expense,
    required this.canModify,
    required this.onEdit,
    required this.onDelete,
  });

  final Expense expense;
  final bool canModify;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xs,
        ),
        leading: IconBadge(icon: categoryIcon(expense.category), size: 42),
        title: Text(
          expense.description,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${expense.category.label} · ${expense.paidByName} ödedi · '
          '${formatDate(expense.createdAt)}',
          style: theme.textTheme.bodySmall,
        ),
        trailing: Text(
          formatKurus(expense.amountKurus),
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Bölüşüm: ${expense.splitType.label}',
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final share in expense.shares)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(child: Text(share.displayName)),
                  if (share.percentBp != null)
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.md),
                      child: Text(formatPercentBp(share.percentBp!)),
                    ),
                  Text(formatKurus(share.amountKurus)),
                ],
              ),
            ),
          if (canModify)
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Düzenle'),
                ),
                TextButton.icon(
                  onPressed: onDelete,
                  icon: Icon(
                    Icons.delete_outline,
                    color: theme.colorScheme.error,
                  ),
                  label: Text(
                    'Sil',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
