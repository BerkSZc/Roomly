import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/session.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/roomly_surfaces.dart';
import '../../auth/application/session_controller.dart';
import '../application/space_details_provider.dart';
import '../data/space_repository.dart';

/// UC2 · Alan bilgileri: koyu özet kartı, doluluk halkası ve rol açıklaması.
class SpaceDetailsScreen extends ConsumerWidget {
  const SpaceDetailsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    if (session is! SessionAuthenticated || session.user.group == null) {
      return const SizedBox.shrink();
    }
    final provider = spaceDetailsProvider((
      groupId: session.user.group!.id,
      userId: session.user.id,
    ));
    return Scaffold(
      appBar: AppBar(title: const Text('Alan Bilgileri')),
      body: SafeArea(
        child: ref
            .watch(provider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => ListView(
                padding: const EdgeInsets.all(AppSpacing.xl),
                children: [
                  Text(
                    error is ApiException
                        ? error.message
                        : 'Alan bilgileri alınamadı.',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SecondaryButton(
                    label: 'Tekrar Dene',
                    onPressed: () => ref.invalidate(provider),
                  ),
                ],
              ),
              data: (space) => ListView(
                padding: const EdgeInsets.all(AppSpacing.screen),
                children: [
                  FadeSlideIn(child: _SpaceHero(space: space)),
                  const SectionLabel('Rolün'),
                  FadeSlideIn(
                    index: 1,
                    child: SurfaceCard(
                      child: Row(
                        children: [
                          IconBadge(
                            icon: space.group.isAdmin
                                ? Icons.verified_outlined
                                : Icons.person_outline,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Text(
                              space.group.isAdmin
                                  ? 'Alanı sen kurdun; üyeleri ve alanın '
                                        'kapanışını sen yönetirsin.'
                                  : 'Alanın üyesisin; giderleri, borçları ve '
                                        'görevleri birlikte takip edersiniz.',
                              style: const TextStyle(color: AppColors.muted),
                            ),
                          ),
                        ],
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

/// Koyu alan kartı: ad, tür ve rol etiketleri, dolulukla dolan halka.
class _SpaceHero extends StatelessWidget {
  const _SpaceHero({required this.space});

  final SpaceDetails space;

  @override
  Widget build(BuildContext context) {
    final ratio = space.capacity == 0
        ? 0.0
        : space.memberCount / space.capacity;
    return HeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            space.group.name,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              Pill(
                label: space.group.type,
                icon: Icons.home_rounded,
                onDark: true,
              ),
              Pill(
                label: space.group.isAdmin ? 'Yönetici' : 'Üye',
                icon: space.group.isAdmin
                    ? Icons.verified_rounded
                    : Icons.person_rounded,
                accent: space.group.isAdmin,
                onDark: true,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Row(
            children: [
              ProgressRing(
                value: ratio,
                size: 76,
                center: const Icon(
                  Icons.people_alt_rounded,
                  color: AppColors.lime,
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Doluluk',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onInkMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${space.memberCount} / ${space.capacity} kişi',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      space.memberCount >= space.capacity
                          ? 'Alan dolu'
                          : '${space.capacity - space.memberCount} kişilik yer var',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.onInkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
