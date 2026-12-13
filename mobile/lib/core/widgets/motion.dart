import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_tokens.dart';

/// Açılışta hafifçe yukarı süzülerek beliren öğe. [index] sıralı (staggered) gecikme verir.
///
/// Zamanlayıcı kullanmaz: gecikme, tek animasyonun içinde bir `Interval` olarak işlenir.
/// Liste kaydırılırken sonradan kurulan öğeler animasyonsuz gelir; böylece kaydırma
/// sırasında kartlar yerinden oynamaz.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> {
  static const _step = 45;
  static const _maxSteps = 6;

  bool? _animate;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animate ??=
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false) &&
        _scrollOffset() == 0;
  }

  double _scrollOffset() {
    final position = Scrollable.maybeOf(context)?.position;
    if (position == null || !position.hasPixels) return 0;
    return position.pixels;
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    if (_animate != true) return child;
    final delay = math.min(widget.index, _maxSteps) * _step;
    final total = AppMotion.enter.inMilliseconds + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: AppMotion.curve),
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - value)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// 0'dan [value]'ya yumuşakça dolan sayı; değer değişince eski değerden yenisine akar.
class AnimatedCount extends StatelessWidget {
  const AnimatedCount({super.key, required this.value, required this.builder});

  final double value;
  final Widget Function(BuildContext context, double value) builder;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return builder(context, value);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: AppMotion.count,
      curve: AppMotion.curve,
      builder: (context, current, _) => builder(context, current),
    );
  }
}

/// [value] (0–1) oranında dolan dairesel ilerleme; ortasına [center] konur.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    this.size = 72,
    this.stroke = 7,
    this.color = AppColors.lime,
    this.trackColor = AppColors.inkRaised,
    this.center,
  });

  final double value;
  final double size;
  final double stroke;
  final Color color;
  final Color trackColor;
  final Widget? center;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: AnimatedCount(
        value: value.clamp(0, 1).toDouble(),
        builder: (context, current) => Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CircularProgressIndicator(
                value: current,
                strokeWidth: stroke,
                strokeCap: StrokeCap.round,
                color: color,
                backgroundColor: trackColor,
              ),
            ),
            ?center,
          ],
        ),
      ),
    );
  }
}
