import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/roomly_surfaces.dart';
import '../data/debt_models.dart';

/// Net durum ve kişi başına bakiyeler (DEBT-08, DEBT-10).
///
/// Alacak ve borç ayrı satırlarda durur: farklı kişilere olan borçlar birbirini
/// mahsup edip "Hesabın temiz" sonucunu üretmez. Netleşme yalnızca aynı kişiyle
/// olan borçlarda yapılır ve kişi başına satırlarda görünür.
class DebtSummaryCard extends StatelessWidget {
  const DebtSummaryCard({super.key, required this.overview});

  final DebtOverview overview;

  static int _kurus(double amount) => (amount * 100).round();

  @override
  Widget build(BuildContext context) {
    final owedToMe = overview.totalOwedToMe;
    final iOwe = overview.totalIOwe;
    final settledCount = overview.debts.where((d) => d.isSettled).length;
    final openCount = overview.debts.length - settledCount;
    final volume = overview.debts.fold<double>(0, (sum, d) => sum + d.amount);
    const headline = TextStyle(
      fontSize: 22,
      height: 1.2,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.4,
      color: AppColors.lime,
    );

    return HeroCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.sm,
        AppSpacing.screen,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Net durumun',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.onInkMuted,
                  ),
                ),
              ),
              IconBadge(
                icon: overview.isSettledUp
                    ? Icons.check_rounded
                    : Icons.swap_horiz_rounded,
                tone: overview.isSettledUp ? BadgeTone.lime : BadgeTone.dark,
                size: 28,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          if (overview.isSettledUp)
            const Text('Hesabın temiz', style: headline)
          else ...[
            if (owedToMe > 0)
              Text('Sana borçlu: ${formatAmount(owedToMe)}', style: headline),
            if (iOwe > 0)
              Text(
                'Senin borcun: ${formatAmount(iOwe)}',
                style: headline.copyWith(
                  color: owedToMe > 0 ? Colors.white : AppColors.lime,
                ),
              ),
          ],
          for (final balance in overview.balances) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: balance.net > 0
                        ? AppColors.lime
                        : AppColors.onInkMuted,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    balance.net > 0
                        ? '${balance.user.displayName} sana ${formatAmount(balance.net)} borçlu'
                        : '${balance.user.displayName} kişisine ${formatAmount(balance.net.abs())} borcun var',
                    style: const TextStyle(fontSize: 14, color: Colors.white),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: HeroMetric(
                  label: 'Toplam hacim',
                  value: MoneyText(
                    kurus: _kurus(volume),
                    size: 16,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: HeroMetric(
                  label: 'Açık işlem',
                  value: AnimatedCount(
                    value: openCount.toDouble(),
                    builder: (context, v) => Text('${v.round()}'),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: HeroMetric(
                  label: 'Kapanan işlem',
                  value: AnimatedCount(
                    value: settledCount.toDouble(),
                    builder: (context, v) => Text('${v.round()}'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
