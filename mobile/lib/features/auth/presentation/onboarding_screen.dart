import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/session.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/roomly_surfaces.dart';
import '../application/session_controller.dart';

/// Grubu olmayan kullanıcının ilk ekranı: alan kur (UC2) ya da koda katıl (UC3).
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final name = session is SessionAuthenticated
        ? session.user.displayName
        : '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hoş geldin'),
        actions: [
          IconButton(
            tooltip: 'Çıkış yap',
            icon: const Icon(Icons.logout),
            onPressed: () =>
                ref.read(sessionControllerProvider.notifier).logout(),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            FadeSlideIn(
              child: HeroCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Pill(
                      label: 'Roomly',
                      icon: Icons.cottage_rounded,
                      accent: true,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'Merhaba $name',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    const Text(
                      'Başlamak için yeni bir yaşam alanı kur ya da ev arkadaşının paylaştığı davet koduyla katıl.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: AppColors.onInkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SectionLabel('Nasıl başlamak istersin?'),
            FadeSlideIn(
              index: 1,
              child: _ChoiceCard(
                icon: Icons.add_home_outlined,
                tone: BadgeTone.lime,
                title: 'Alan Kur',
                subtitle:
                    'Ev ya da yurt odası oluştur, arkadaşlarını davet et.',
                onTap: () => context.go('/onboarding/create-group'),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            FadeSlideIn(
              index: 2,
              child: _ChoiceCard(
                icon: Icons.vpn_key_outlined,
                tone: BadgeTone.dark,
                title: 'Koda Katıl',
                subtitle:
                    'Sana gönderilen davet koduyla mevcut bir alana katıl.',
                onTap: () => context.go('/join'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.icon,
    required this.tone,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final BadgeTone tone;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SurfaceCard(
      onTap: onTap,
      semanticLabel: title,
      child: Row(
        children: [
          IconBadge(icon: icon, tone: tone, size: 48),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
        ],
      ),
    );
  }
}
