import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_tokens.dart';
import '../data/debt_models.dart';

/// Net durum ve kişi başına bakiyeler (DEBT-08, DEBT-10).
///
/// Alacak ve borç ayrı satırlarda durur: farklı kişilere olan borçlar birbirini
/// mahsup edip "Hesabın temiz" sonucunu üretmez. Netleşme yalnızca aynı kişiyle
/// olan borçlarda yapılır ve kişi başına satırlarda görünür.
class DebtSummaryCard extends StatelessWidget {
  const DebtSummaryCard({super.key, required this.overview});

  final DebtOverview overview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final owedToMe = overview.totalOwedToMe;
    final iOwe = overview.totalIOwe;

    return Card(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.lg,
        AppSpacing.screen,
        AppSpacing.sm,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Net durumun', style: theme.textTheme.labelLarge),
            const SizedBox(height: AppSpacing.xs),
            if (overview.isSettledUp)
              Text('Hesabın temiz', style: theme.textTheme.titleLarge)
            else ...[
              if (owedToMe > 0)
                Text(
                  'Sana borçlu: ${formatAmount(owedToMe)}',
                  style: theme.textTheme.titleLarge,
                ),
              if (iOwe > 0)
                Text(
                  'Senin borcun: ${formatAmount(iOwe)}',
                  style: theme.textTheme.titleLarge,
                ),
            ],
            for (final balance in overview.balances) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                balance.net > 0
                    ? '${balance.user.displayName} sana ${formatAmount(balance.net)} borçlu'
                    : '${balance.user.displayName} kişisine ${formatAmount(balance.net.abs())} borcun var',
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
