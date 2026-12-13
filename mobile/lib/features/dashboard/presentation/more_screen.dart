import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/session.dart';
import '../../../core/modules/app_module.dart';
import '../../../core/modules/module_registry.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/roomly_surfaces.dart';
import '../../auth/application/session_controller.dart';

/// "Diğer" sekmesi: profil, alt barda olmayan modüller, sistem durumu, çıkış (spec 0005 AC-3).
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final modules = ref
        .watch(appModulesProvider)
        .where((m) => m.placement == ModulePlacement.more);
    final theme = Theme.of(context);
    final user = session is SessionAuthenticated ? session.user : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Diğer')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.sm,
          AppSpacing.screen,
          AppSpacing.xl * 3,
        ),
        children: [
          if (user != null)
            FadeSlideIn(
              child: HeroCard(
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: AppColors.lime,
                      foregroundColor: AppColors.ink,
                      child: Text(
                        AvatarStack.initials(user.displayName),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.onInkMuted,
                            ),
                          ),
                          if (user.group case final group?) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Pill(
                              label: group.name,
                              icon: Icons.cottage_rounded,
                              onDark: true,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SectionLabel('Yaşam Alanı Yönetimi'),
          FadeSlideIn(
            index: 1,
            child: _MenuGroup(
              children: [
                for (final module in modules)
                  ListTile(
                    leading: IconBadge(icon: module.icon, size: 38),
                    title: Text(module.title),
                    subtitle: module.isPlaceholder
                        ? Text('${module.ucCode} · ${module.owner}')
                        : null,
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.muted,
                    ),
                    onTap: () => context.go(module.path),
                  ),
              ],
            ),
          ),
          const SectionLabel('Hesap & Sistem'),
          FadeSlideIn(
            index: 2,
            child: _MenuGroup(
              children: [
                ListTile(
                  leading: const IconBadge(
                    icon: Icons.monitor_heart_outlined,
                    size: 38,
                  ),
                  title: const Text('Sistem durumu'),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.muted,
                  ),
                  onTap: () => context.push('/system'),
                ),
                ListTile(
                  leading: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(38 * 0.32),
                    ),
                    child: Icon(
                      Icons.logout_rounded,
                      size: 19,
                      color: theme.colorScheme.error,
                    ),
                  ),
                  title: Text(
                    'Çıkış yap',
                    style: TextStyle(
                      color: theme.colorScheme.error,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () =>
                      ref.read(sessionControllerProvider.notifier).logout(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Beyaz kart içinde ince çizgilerle ayrılmış menü satırları.
class _MenuGroup extends StatelessWidget {
  const _MenuGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: SurfaceCard.surfaceDecoration(context),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) const Divider(height: 1, indent: 68),
              child,
            ],
          ],
        ),
      ),
    );
  }
}
