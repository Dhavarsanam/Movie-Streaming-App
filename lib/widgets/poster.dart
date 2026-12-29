import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/movie.dart';

/// A photo that fades in over painted artwork. The painting shows while the
/// photo loads and stays if the device is offline.
class Artwork extends StatelessWidget {
  const Artwork(this.movie, {super.key, this.showTitle = false, this.radius = 18});

  final Movie movie;
  final bool showTitle;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(child: CustomPaint(painter: ScenePainter(movie))),
          Image.network(
            movie.photoUrl,
            key: ValueKey(movie.id),
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            frameBuilder: (_, child, frame, immediate) => immediate
                ? child
                : AnimatedOpacity(
                    opacity: frame == null ? 0 : 1,
                    duration: const Duration(milliseconds: 500),
                    child: child,
                  ),
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
          if (showTitle)
            DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.center,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black87],
                ),
              ),
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Text(
                    movie.title.toUpperCase(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.1,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ScenePainter extends CustomPainter {
  ScenePainter(this.movie);

  final Movie movie;

  @override
  void paint(Canvas canvas, Size size) {
    final dark = movie.colors[0], mid = movie.colors[1], light = movie.colors[2];
    final w = size.width, h = size.height;
    final rnd = math.Random(movie.id.codeUnits.fold<int>(0, (a, b) => a * 31 + b));
    final rect = Offset.zero & size;

    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [dark, Color.lerp(dark, mid, .55)!, dark],
        ).createShader(rect),
    );
    for (var i = 0; i < 60; i++) {
      canvas.drawCircle(
        Offset(rnd.nextDouble() * w, rnd.nextDouble() * h * .65),
        rnd.nextDouble() * 1.3,
        Paint()..color = Colors.white.withValues(alpha: .15 + rnd.nextDouble() * .6),
      );
    }

    void glow(Offset c, double r, Color color) => canvas.drawCircle(
          c,
          r,
          Paint()
            ..shader = RadialGradient(
              colors: [color.withValues(alpha: .8), color.withValues(alpha: 0)],
            ).createShader(Rect.fromCircle(center: c, radius: r)),
        );

    void orb(Offset c, double r) {
      glow(c, r * 2.1, mid);
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-.5, -.6),
            radius: 1.1,
            colors: [light, mid, dark],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    // Filled silhouette layer built from a height function.
    void ridge(double base, double Function(double x) lift, Color color) {
      final path = Path()..moveTo(0, h);
      for (var i = 0; i <= 40; i++) {
        final x = i / 40;
        path.lineTo(x * w, h * (base - lift(x)));
      }
      path
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    }

    final unit = math.min(w, h);
    switch (movie.scene) {
      case Scene.planet:
        orb(Offset(w * .58, h * .38), unit * .28);
        canvas.save();
        canvas.translate(w * .58, h * .38);
        canvas.rotate(-.35);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: unit * .95, height: unit * .2),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = unit * .012
            ..color = light.withValues(alpha: .75),
        );
        canvas.restore();
        ridge(.82, (x) => math.sin(x * math.pi) * .07, dark);
      case Scene.mountains:
        orb(Offset(w * .5, h * .34), unit * .2);
        for (var layer = 0; layer < 3; layer++) {
          final phase = rnd.nextDouble() * 6;
          ridge(
            .68 + layer * .11,
            (x) => math.sin(x * 9 + phase).abs() * .13 + math.sin(x * 23 + phase) * .025,
            Color.lerp(mid, dark, .35 + layer * .3)!,
          );
        }
      case Scene.city:
        orb(Offset(w * .72, h * .24), unit * .15);
        for (var layer = 0; layer < 2; layer++) {
          var x = 0.0;
          while (x < w) {
            final bw = math.max(2.0, w * (.07 + rnd.nextDouble() * .09));
            final top = h * (.42 + layer * .18 + rnd.nextDouble() * .18);
            canvas.drawRect(
              Rect.fromLTWH(x, top, bw, h - top),
              Paint()..color = Color.lerp(mid, dark, .65 + layer * .3)!,
            );
            for (var y = top + 6; y < h * .92; y += 11) {
              if (rnd.nextDouble() > .55) {
                canvas.drawRect(
                  Rect.fromLTWH(x + bw * .25, y, bw * .18, 3),
                  Paint()..color = light.withValues(alpha: .8),
                );
              }
            }
            x += bw + 2;
          }
        }
      case Scene.waves:
        orb(Offset(w * .5, h * .28), unit * .14);
        for (var layer = 0; layer < 5; layer++) {
          ridge(
            .56 + layer * .09,
            (x) => math.sin(x * 8 + layer * 1.7) * .03,
            Color.lerp(mid, dark, layer / 4.5)!.withValues(alpha: .88),
          );
        }
      case Scene.portal:
        final c = Offset(w * .5, h * .42);
        glow(c, unit * .6, mid);
        for (var i = 7; i > 0; i--) {
          canvas.drawOval(
            Rect.fromCenter(center: c, width: unit * .1 * i, height: unit * .135 * i),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = light.withValues(alpha: 1 - i * .12),
          );
        }
        ridge(.8, (x) => 0, dark);
        canvas.drawCircle(Offset(c.dx, h * .69), unit * .028, Paint()..color = Colors.black);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(c.dx - unit * .035, h * .71, unit * .07, h * .1),
            Radius.circular(unit * .03),
          ),
          Paint()..color = Colors.black,
        );
      case Scene.dunes:
        orb(Offset(w * .36, h * .3), unit * .22);
        for (var layer = 0; layer < 3; layer++) {
          ridge(
            .66 + layer * .11,
            (x) => math.sin(x * 4.5 + layer * 2.3) * .07,
            Color.lerp(mid, dark, .15 + layer * .35)!,
          );
        }
    }
  }

  @override
  bool shouldRepaint(ScenePainter old) => old.movie.id != movie.id;
}
