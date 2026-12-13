import 'package:material_ui/material_ui.dart';

import '../theme/app_tokens.dart';
import 'roomly_pressable.dart';

/// Koyu orman tonlu özet kartı. Sağ üstte hafif lime ışıma, üstünde açık renk yazı.
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.xl - 2),
    this.margin = EdgeInsets.zero,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.inkDeep,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2E141C16),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          const Positioned(
            top: -70,
            right: -50,
            child: _Glow(size: 190, opacity: 0.22),
          ),
          const Positioned(
            bottom: -90,
            left: -60,
            child: _Glow(size: 170, opacity: 0.08),
          ),
          Padding(
            padding: padding,
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white),
              child: IconTheme.merge(
                data: const IconThemeData(color: Colors.white),
                child: child,
              ),
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: margin,
      child: onTap == null ? card : RoomlyPressable(onTap: onTap, child: card),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              AppColors.lime.withValues(alpha: opacity),
              AppColors.lime.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}

/// Beyaz yüzey kartı: ince kenarlık, çok hafif doğal gölge. [onTap] varsa basınca esner.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.margin = EdgeInsets.zero,
    this.onTap,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final card = DecoratedBox(
      decoration: surfaceDecoration(context),
      child: Padding(padding: padding, child: child),
    );
    return Padding(
      padding: margin,
      child: onTap == null
          ? card
          : RoomlyPressable(
              onTap: onTap,
              semanticLabel: semanticLabel,
              child: card,
            ),
    );
  }

  static BoxDecoration surfaceDecoration(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final scheme = Theme.of(context).colorScheme;
    return BoxDecoration(
      color: isLight ? AppColors.card : scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(AppRadius.xl),
      border: Border.all(
        color: isLight ? AppColors.cardBorder : scheme.outlineVariant,
      ),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0D1F2E23),
          blurRadius: 14,
          offset: Offset(0, 4),
        ),
      ],
    );
  }
}

/// İkon rozetinin renk biçimi.
enum BadgeTone { soft, dark, lime }

/// Yuvarlatılmış kare ikon rozeti.
class IconBadge extends StatelessWidget {
  const IconBadge({
    super.key,
    required this.icon,
    this.tone = BadgeTone.soft,
    this.size = 44,
  });

  final IconData icon;
  final BadgeTone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (tone) {
      BadgeTone.soft => (AppColors.limeSoft, AppColors.ink),
      BadgeTone.dark => (AppColors.inkDeep, AppColors.lime),
      BadgeTone.lime => (AppColors.lime, AppColors.ink),
    };
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, size: size * 0.5, color: foreground),
    );
  }
}

/// Koyu ya da lime zeminli küçük etiket (rol, durum).
class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.label,
    this.icon,
    this.onDark = false,
    this.accent = false,
  });

  final String label;
  final IconData? icon;

  /// Koyu kart üstünde mi.
  final bool onDark;

  /// Lime vurgulu mu.
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final background = accent
        ? AppColors.lime
        : (onDark ? AppColors.inkRaised : AppColors.limeSoft);
    final foreground = accent || !onDark ? AppColors.ink : Colors.white;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

/// Üst üste binen baş harf avatarları; koyu ve lime sırayla. Fazlası "+N" olur.
class AvatarStack extends StatelessWidget {
  const AvatarStack({
    super.key,
    required this.names,
    this.max = 5,
    this.size = 34,
    this.ringColor = AppColors.inkDeep,
  });

  final List<String> names;
  final int max;
  final double size;
  final Color ringColor;

  static String initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    final letters = parts.take(2).map((p) => p.characters.first.toUpperCase());
    return letters.isEmpty ? '?' : letters.join();
  }

  @override
  Widget build(BuildContext context) {
    final shown = names.take(max).toList();
    final extra = names.length - shown.length;
    final items = [
      for (var i = 0; i < shown.length; i++)
        _Avatar(
          label: initials(shown[i]),
          lime: i.isOdd,
          size: size,
          ring: ringColor,
        ),
      if (extra > 0)
        _Avatar(label: '+$extra', lime: false, size: size, ring: ringColor),
    ];
    final step = size * 0.68;
    return Semantics(
      label: '${names.length} kişi',
      child: SizedBox(
        height: size,
        width: items.isEmpty ? 0 : step * (items.length - 1) + size,
        child: Stack(
          children: [
            for (var i = 0; i < items.length; i++)
              Positioned(left: step * i, child: items[i]),
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.label,
    required this.lime,
    required this.size,
    required this.ring,
  });

  final String label;
  final bool lime;
  final double size;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: lime ? AppColors.lime : AppColors.inkRaised,
        border: Border.all(color: ring, width: 2),
      ),
      child: ExcludeSemantics(
        child: Text(
          label,
          style: TextStyle(
            fontSize: size * 0.36,
            fontWeight: FontWeight.w800,
            color: lime ? AppColors.ink : AppColors.lime,
          ),
        ),
      ),
    );
  }
}

/// Koyu kart üstünde küçük metrik: üstte soluk etiket, altta değer.
class HeroMetric extends StatelessWidget {
  const HeroMetric({super.key, required this.label, required this.value});

  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.inkRaised,
        borderRadius: BorderRadius.circular(AppRadius.md + 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.onInkMuted,
            ),
          ),
          const SizedBox(height: 2),
          DefaultTextStyle.merge(
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: value,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bölüm başlığı: kalın kısa başlık, isteğe bağlı sağ eylem.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.title, {super.key, this.trailing, this.padding});

  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          padding ??
          const EdgeInsets.fromLTRB(0, AppSpacing.xl, 0, AppSpacing.md),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Kuruş tutarını büyük lira + küçük kuruş olarak yazar ("1.250" ",00 ₺").
class MoneyText extends StatelessWidget {
  const MoneyText({
    super.key,
    required this.kurus,
    this.size = 34,
    this.color = AppColors.lime,
  });

  final int kurus;
  final double size;
  final Color color;

  static String lira(int kurus) {
    final digits = (kurus.abs() ~/ 100).toString();
    final buffer = StringBuffer(kurus < 0 ? '-' : '');
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final cents = (kurus.abs() % 100).toString().padLeft(2, '0');
    return Semantics(
      label: '${lira(kurus)},$cents lira',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              lira(kurus),
              style: TextStyle(
                fontSize: size,
                height: 1,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              ',$cents ₺',
              style: TextStyle(
                fontSize: size * 0.48,
                fontWeight: FontWeight.w700,
                color: color.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Form ekranlarının üstündeki giriş başlığı: koyu rozet, kalın başlık, soluk açıklama.
class ScreenIntro extends StatelessWidget {
  const ScreenIntro({
    super.key,
    required this.icon,
    required this.title,
    this.message,
  });

  final IconData icon;
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconBadge(icon: icon, tone: BadgeTone.dark, size: 52),
        const SizedBox(height: AppSpacing.lg),
        Text(
          title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        if (message case final message?) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.muted),
          ),
        ],
      ],
    );
  }
}
