import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_tokens.dart';

/// Basılınca hafifçe esneyen (0.97) dokunma yüzeyi.
///
/// [onTap] verilirse çocuğun üstüne dalga efektli bir dokunma katmanı koyar ve dokunuşta hafif
/// titreşim verir. Verilmezse yalnızca görsel geri bildirim verir; içteki düğmenin kendi
/// `onPressed`'i çalışır (ör. `FilledButton`'ı sarmak için).
class RoomlyPressable extends StatefulWidget {
  const RoomlyPressable({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius = const BorderRadius.all(Radius.circular(AppRadius.xl)),
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius borderRadius;
  final String? semanticLabel;

  @override
  State<RoomlyPressable> createState() => _RoomlyPressableState();
}

class _RoomlyPressableState extends State<RoomlyPressable> {
  bool _pressed = false;

  void _set(bool pressed) {
    if (_pressed != pressed && mounted) setState(() => _pressed = pressed);
  }

  void _tap() {
    HapticFeedback.lightImpact();
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    Widget child = widget.child;
    if (widget.onTap != null) {
      child = Stack(
        children: [
          child,
          Positioned.fill(
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: widget.borderRadius,
                onTap: _tap,
                child: widget.semanticLabel == null
                    ? null
                    : Semantics(button: true, label: widget.semanticLabel),
              ),
            ),
          ),
        ],
      );
    }
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _pressed && !reduceMotion ? AppMotion.pressedScale : 1,
        duration: AppMotion.press,
        curve: AppMotion.curve,
        child: child,
      ),
    );
  }
}
