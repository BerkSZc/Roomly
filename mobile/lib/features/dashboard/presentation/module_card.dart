import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/modules/app_module.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/roomly_surfaces.dart';

/// Kartın yerleşimi: Ana Sayfa'nın üstündeki ikili hızlı erişim kutusu ya da liste satırı.
enum ModuleCardVariant { quick, list }

/// Ana Sayfa'da bir modülün kartı (spec 0005 AC-4). Rozet, başlık ve ok her zaman
/// buradan çizilir; modülün [AppModule.dashboardCardBuilder]'ı yalnızca alt satırı verir.
/// Builder yoksa [captions] içindeki kısa açıklama gösterilir. Dokununca modül açılır.
class ModuleCard extends StatelessWidget {
  const ModuleCard({
    super.key,
    required this.module,
    this.variant = ModuleCardVariant.list,
  });

  final AppModule module;
  final ModuleCardVariant variant;

  /// Kendi alt satırını vermeyen modüller için varsayılan açıklamalar.
  static const captions = <String, String>{
    'debts': 'Kim kime ne kadar borçlu',
    'chores': 'Haftalık görev dağılımı',
    'shopping': 'Ortak alışveriş listesi',
    'rules': 'Ev kuralları ve onaylar',
  };

  Widget? _subtitle(BuildContext context) {
    final custom = module.dashboardCardBuilder;
    if (custom != null) return custom(context);
    final caption = captions[module.id];
    return caption == null ? null : Text(caption);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitle = _subtitle(context);
    final subtitleWidget = subtitle == null
        ? null
        : DefaultTextStyle.merge(
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.muted,
              height: 1.3,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            child: subtitle,
          );
    final title = Text(
      module.title,
      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    );

    return SurfaceCard(
      onTap: () => context.go(module.path),
      semanticLabel: module.title,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: switch (variant) {
        ModuleCardVariant.quick => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                IconBadge(icon: module.icon, tone: BadgeTone.lime),
                const Spacer(),
                const Icon(
                  Icons.arrow_outward_rounded,
                  size: 20,
                  color: AppColors.muted,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            title,
            if (subtitleWidget != null) ...[
              const SizedBox(height: 2),
              subtitleWidget,
            ],
          ],
        ),
        ModuleCardVariant.list => Row(
          children: [
            IconBadge(icon: module.icon),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  title,
                  if (subtitleWidget != null) ...[
                    const SizedBox(height: 2),
                    subtitleWidget,
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ],
        ),
      },
    );
  }
}
