import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_tokens.dart';
import '../data/rules_models.dart';

/// Tek öneri kartı: durum, metin, öneren, oy sayıları ve oy düğmeleri
/// (RULE-09).
class RuleCard extends StatelessWidget {
  const RuleCard({
    super.key,
    required this.rule,
    required this.busy,
    required this.onVote,
  });

  final RuleProposal rule;
  final bool busy;
  final ValueChanged<bool> onVote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final required = rule.requiredYes;
    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screen,
        vertical: AppSpacing.sm,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _StatusChip(rule.status),
            const SizedBox(height: AppSpacing.md),
            Text(rule.text, style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text('Öneren: ${rule.proposedBy.displayName}', style: muted),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Evet: ${rule.yesCount} · Hayır: ${rule.noCount}',
              style: theme.textTheme.bodyLarge,
            ),
            if (required != null) ...[
              const SizedBox(height: AppSpacing.sm),
              LinearProgressIndicator(
                value: (rule.yesCount / required).clamp(0, 1).toDouble(),
                semanticsLabel: 'Kabul için gereken evet oyları',
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Kabul için $required evet gerekli '
                '(${rule.memberCount} üye)',
                style: muted,
              ),
            ],
            if (rule.canVote) ...[
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: busy ? null : () => onVote(false),
                      child: const Text('Reddet'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: FilledButton(
                      onPressed: busy ? null : () => onVote(true),
                      child: const Text('Onayla'),
                    ),
                  ),
                ],
              ),
            ] else if (rule.myVote != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                rule.myVote! ? 'Oyun: Evet' : 'Oyun: Hayır',
                style: theme.textTheme.labelLarge,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.status);

  final RuleStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (background, foreground) = switch (status) {
      RuleStatus.pending => (
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
      ),
      RuleStatus.accepted => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      RuleStatus.rejected => (scheme.errorContainer, scheme.onErrorContainer),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Text(
          status.label,
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: foreground),
        ),
      ),
    );
  }
}
