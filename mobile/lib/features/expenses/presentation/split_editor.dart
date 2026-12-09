import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_text_field.dart';
import '../data/expense_models.dart';
import '../data/money.dart';

/// "Kimler dahil?" seçimi, bölüşüm tipi, kişi başı değerler ve hesaplanan pay önizlemesi.
class SplitEditor extends StatelessWidget {
  const SplitEditor({
    super.key,
    required this.members,
    required this.selected,
    required this.splitType,
    required this.controllers,
    required this.onToggle,
    required this.onSplitType,
    required this.onChanged,
    this.preview,
    this.error,
  });

  final List<ExpenseMember> members;
  final Set<String> selected;
  final SplitType splitType;
  final Map<String, TextEditingController> controllers;
  final void Function(String userId, bool selected) onToggle;
  final ValueChanged<SplitType> onSplitType;
  final VoidCallback onChanged;

  /// Geçerli girişte hesaplanan paylar (kullanıcı → kuruş).
  final Map<String, int>? preview;

  /// Bölüşüm hatası (yüzde / tutar toplamı, kimse seçilmedi vb.).
  final String? error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final names = {for (final m in members) m.userId: m.displayName};
    final chosen = members.where((m) => selected.contains(m.userId)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Kimler dahil?', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final member in members)
              FilterChip(
                label: Text(member.displayName),
                selected: selected.contains(member.userId),
                onSelected: (value) => onToggle(member.userId, value),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        Text('Bölüşüm tipi', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        SegmentedButton<SplitType>(
          showSelectedIcon: false,
          segments: [
            for (final type in SplitType.values)
              ButtonSegment(value: type, label: Text(type.label)),
          ],
          selected: {splitType},
          onSelectionChanged: (value) => onSplitType(value.first),
        ),
        if (splitType != SplitType.equal) ...[
          const SizedBox(height: AppSpacing.lg),
          for (final member in chosen) ...[
            AppTextField(
              label:
                  '${member.displayName} (${splitType == SplitType.percent ? '%' : '₺'})',
              controller: controllers[member.userId],
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => onChanged(),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
        ],
        if (error != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            error!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ] else if (preview != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text('Paylar', style: theme.textTheme.labelLarge),
          for (final entry in preview!.entries)
            Text(
              '${names[entry.key] ?? entry.key}: ${formatKurus(entry.value)}',
            ),
        ],
      ],
    );
  }
}
