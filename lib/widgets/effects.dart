import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Frosted glass surface.
class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, this.radius = 22, this.padding});

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            color: context.isDark
                ? Colors.white.withValues(alpha: .07)
                : Colors.white.withValues(alpha: .7),
            border: Border.all(color: context.fade(.1)),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Springy press feedback.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool down = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => down = true),
        onTapUp: (_) => setState(() => down = false),
        onTapCancel: () => setState(() => down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: down ? .94 : 1,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Tilts its child in 3D toward the finger or mouse, with a moving glare.
class Tilt3D extends StatefulWidget {
  const Tilt3D({super.key, required this.child, this.radius = 24});

  final Widget child;
  final double radius;

  @override
  State<Tilt3D> createState() => _Tilt3DState();
}

class _Tilt3DState extends State<Tilt3D> {
  Offset tilt = Offset.zero;

  void _move(Offset local) {
    final size = context.size;
    if (size == null || size.isEmpty) return;
    setState(() => tilt = Offset(
          (local.dx / size.width * 2 - 1).clamp(-1.0, 1.0),
          (local.dy / size.height * 2 - 1).clamp(-1.0, 1.0),
        ));
  }

  void _reset() => setState(() => tilt = Offset.zero);

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onHover: (e) => _move(e.localPosition),
      onExit: (_) => _reset(),
      child: Listener(
        onPointerDown: (e) => _move(e.localPosition),
        onPointerMove: (e) => _move(e.localPosition),
        onPointerUp: (_) => _reset(),
        onPointerCancel: (_) => _reset(),
        child: TweenAnimationBuilder<Offset>(
          tween: Tween(begin: Offset.zero, end: tilt),
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
          child: widget.child,
          builder: (_, t, child) => Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, .0015)
              ..rotateX(t.dy * .18)
              ..rotateY(-t.dx * .18),
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                child!,
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(widget.radius),
                        gradient: RadialGradient(
                          center: Alignment(-t.dx, -t.dy),
                          colors: [
                            Colors.white.withValues(alpha: .16 * math.min(1, t.distance)),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Staggered fade-and-rise entrance.
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child, this.order = 0});

  final Widget child;
  final int order;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final int delay = 80 * math.min(widget.order, 8);
  late final controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 550 + delay),
  )..forward();
  late final animation = CurvedAnimation(
    parent: controller,
    curve: Interval(delay / (550 + delay), 1, curve: Curves.easeOutCubic),
  );

  @override
  void dispose() {
    animation.dispose();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, .15), end: Offset.zero).animate(animation),
        child: widget.child,
      ),
    );
  }
}

/// Slowly drifting colour blobs behind a screen.
class Aurora extends StatefulWidget {
  const Aurora({super.key, required this.child});

  final Widget child;

  @override
  State<Aurora> createState() => _AuroraState();
}

class _AuroraState extends State<Aurora> with SingleTickerProviderStateMixin {
  late final controller =
      AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: context.bg),
        RepaintBoundary(
          child: CustomPaint(
            painter: _AuroraPainter(controller, context.isDark ? .22 : .13),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _AuroraPainter extends CustomPainter {
  _AuroraPainter(this.t, this.strength) : super(repaint: t);

  final Animation<double> t;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    const colors = [AppColors.primary, AppColors.violet, AppColors.cyan];
    for (var i = 0; i < 3; i++) {
      final a = t.value * 2 * math.pi + i * 2.1;
      final c = Offset(
        size.width * (.5 + .45 * math.cos(a)),
        size.height * (.18 + i * .3 + .08 * math.sin(a)),
      );
      final r = size.width * .75;
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [colors[i].withValues(alpha: strength), colors[i].withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }
  }

  @override
  bool shouldRepaint(_AuroraPainter old) => old.strength != strength;
}
