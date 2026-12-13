import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/session.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/roomly_surfaces.dart';
import '../../expenses/application/expense_providers.dart';
import '../../expenses/data/expense_models.dart';

/// Ana Sayfa'nın üstündeki koyu "Yaşam Alanı Özet Kartı": alan adı, tür ve rol
/// etiketleri, ev arkadaşlarının baş harfleri ve bu ayın ortak harcaması.
class SpaceSummaryCard extends ConsumerWidget {
  const SpaceSummaryCard({
    super.key,
    required this.group,
    required this.typeLabel,
    required this.roleLabel,
  });

  final GroupSummary group;
  final String typeLabel;
  final String roleLabel;

  /// Bu takvim ayında eklenen giderlerin toplamı (kuruş) ve adedi.
  static (int, int) monthTotal(List<Expense> expenses, DateTime now) {
    final month = [
      for (final e in expenses)
        if (e.createdAt.toLocal() case final d
            when d.year == now.year && d.month == now.month)
          e.amountKurus,
    ];
    return (month.fold(0, (a, b) => a + b), month.length);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = ref.watch(expenseMembersProvider(group.id)).value;
    final expenses = ref.watch(expenseListProvider(group.id)).value;
    final (total, count) = expenses == null
        ? (0, 0)
        : monthTotal(expenses, DateTime.now());

    return HeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconBadge(
                icon: Icons.cottage_outlined,
                tone: BadgeTone.dark,
                size: 40,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  group.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              Pill(label: typeLabel, icon: Icons.home_rounded, onDark: true),
              Pill(
                label: roleLabel,
                icon: group.isAdmin
                    ? Icons.verified_rounded
                    : Icons.person_rounded,
                accent: group.isAdmin,
                onDark: true,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Bu ayki ortak harcama',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onInkMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    AnimatedCount(
                      value: total.toDouble(),
                      builder: (context, v) => FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: MoneyText(kurus: v.round(), size: 30),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      count == 0 ? 'Henüz kayıt yok' : '$count kayıt',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.onInkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (members != null && members.isNotEmpty)
                AvatarStack(
                  names: [for (final m in members) m.displayName],
                  max: 4,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
