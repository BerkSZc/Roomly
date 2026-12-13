import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/session.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/modules/module_registry.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_snack_bar.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/roomly_surfaces.dart';
import '../../auth/application/session_controller.dart';
import 'module_card.dart';
import 'space_summary_card.dart';

/// Ana Sayfa: selamlama, koyu yaşam alanı özeti, hızlı erişim ve modül kartları (spec 0005 AC-1, AC-4).
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static String typeLabel(String type) => type == 'Yurt' ? 'Yurt' : 'Ev';

  static String roleLabel(String role) => role == 'Admin' ? 'Yönetici' : 'Üye';

  static String _greeting(DateTime now) => switch (now.hour) {
    < 6 => 'İyi geceler',
    < 12 => 'Günaydın',
    < 18 => 'İyi günler',
    _ => 'İyi akşamlar',
  };

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(sessionControllerProvider.notifier).refreshUser();
    } on ApiException catch (e) {
      if (context.mounted) showAppSnackBar(context, e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final modules = ref.watch(appModulesProvider);
    if (session is! SessionAuthenticated) return const SizedBox.shrink();
    final user = session.user;
    final group = user.group;
    final theme = Theme.of(context);

    final quickIds = {'expenses', 'debts'};
    final quick = modules.where((m) => quickIds.contains(m.id)).toList();
    final rest = modules.where((m) => !quickIds.contains(m.id)).toList();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => _refresh(context, ref),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.lg,
              AppSpacing.screen,
              AppSpacing.xl * 3,
            ),
            children: [
              FadeSlideIn(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _greeting(DateTime.now()),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Merhaba ${user.displayName}',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (group != null)
                FadeSlideIn(
                  index: 1,
                  child: SpaceSummaryCard(
                    group: group,
                    typeLabel: typeLabel(group.type),
                    roleLabel: roleLabel(group.role),
                  ),
                ),
              if (quick.isNotEmpty) ...[
                const SectionLabel('Hızlı erişim'),
                FadeSlideIn(
                  index: 2,
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, module) in quick.indexed) ...[
                          if (i > 0) const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: ModuleCard(
                              module: module,
                              variant: ModuleCardVariant.quick,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              const SectionLabel('Modüller'),
              for (final (i, module) in rest.indexed)
                FadeSlideIn(
                  index: i + 3,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: ModuleCard(module: module),
                  ),
                ),
              const SizedBox(height: AppSpacing.lg),
              Center(
                child: Text(
                  'Roomly · birlikte yaşamak daha kolay',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
