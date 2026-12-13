import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/roomly_surfaces.dart';
import '../data/expense_models.dart';

/// Gider listesinin üstündeki koyu özet: toplam ortak harcama, kayıt sayısı ve
/// kullanıcının toplam payı. Tutarlar [MoneyText] ile parça parça yazılır.
class ExpensesSummaryCard extends StatelessWidget {
  const ExpensesSummaryCard({
    super.key,
    required this.expenses,
    required this.userId,
  });

  final List<Expense> expenses;
  final String userId;

  int get _total => expenses.fold(0, (sum, e) => sum + e.amountKurus);

  int get _myShare => expenses.fold(
    0,
    (sum, e) =>
        sum +
        e.shares
            .where((s) => s.userId == userId)
            .fold(0, (a, s) => a + s.amountKurus),
  );

  @override
  Widget build(BuildContext context) {
    return HeroCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Toplam ortak harcama',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.onInkMuted,
            ),
          ),
          const SizedBox(height: 6),
          AnimatedCount(
            value: _total.toDouble(),
            builder: (context, v) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: MoneyText(kurus: v.round()),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: HeroMetric(
                  label: 'Kayıt',
                  value: AnimatedCount(
                    value: expenses.length.toDouble(),
                    builder: (context, v) => Text('${v.round()} gider'),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: HeroMetric(
                  label: 'Senin payın',
                  value: MoneyText(
                    kurus: _myShare,
                    size: 18,
                    color: Colors.white,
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
