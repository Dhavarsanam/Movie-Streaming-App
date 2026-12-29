import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/transitions.dart';
import '../data/app_state.dart';
import '../data/movie.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';
import '../widgets/poster.dart';
import 'auth.dart';
import 'shell.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..forward();
  bool started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    started = true;
    _open(AppScope.of(context));
  }

  /// Goes straight home when somebody is still signed in.
  Future<void> _open(AppState state) async {
    final session = state.resume().catchError((Object error) {
      debugPrint('Could not reopen the session: $error');
      return false;
    });
    await Future<void>.delayed(const Duration(milliseconds: 2500));
    final signedIn = await session;
    if (!mounted) return;
    Navigator.of(context).pushReplacement(cinematicRoute(signedIn
        ? const Shell()
        : state.accounts.setting('onboarded') == 'true'
            ? const AuthScreen()
            : const OnboardingScreen()));
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Aurora(
        child: Center(
          child: AnimatedBuilder(
            animation: controller,
            builder: (_, _) {
              final spin = Curves.easeOutBack.transform(controller.value);
              final text =
                  const Interval(.45, 1, curve: Curves.easeOut).transform(controller.value);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, .002)
                      ..rotateY((1 - spin) * math.pi),
                    child: const LogoMark(size: 110),
                  ),
                  const SizedBox(height: 28),
                  Opacity(
                    opacity: text,
                    child: Text(
                      'LUMORA',
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 4 + 10 * text,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class LogoMark extends StatelessWidget {
  const LogoMark({super.key, this.size = 64});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: AppColors.gradient,
          borderRadius: BorderRadius.circular(size * .3),
          boxShadow: [
            BoxShadow(
              color: AppColors.violet.withValues(alpha: .6),
              blurRadius: size * .5,
            ),
          ],
        ),
        child: Icon(Icons.play_arrow_rounded, size: size * .7, color: Colors.white),
      );
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final pages = PageController();
  int index = 0;

  static const slides = [
    ('Stories in every orbit', 'Movies, series and documentaries, picked for your taste.'),
    ('Watch it your way', 'From SD to Full HD, matched to your connection.'),
    ('Take it offline', 'Download favourites and press play anywhere.'),
  ];

  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  void _finish() {
    AppScope.of(context).accounts.setSetting('onboarded', 'true');
    Navigator.of(context).pushReplacement(cinematicRoute(const AuthScreen()));
  }

  void _next() {
    if (index < slides.length - 1) {
      pages.nextPage(
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOutCubic,
      );
    } else {
      _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Aurora(
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: _finish, child: const Text('Skip')),
              ),
              Expanded(
                child: PageView.builder(
                  controller: pages,
                  itemCount: slides.length,
                  onPageChanged: (i) => setState(() => index = i),
                  itemBuilder: (_, i) => Column(
                    children: [
                      Expanded(child: _Fan(pages: pages, page: i)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Column(
                          children: [
                            Text(
                              slides[i].$1,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              slides[i].$2,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: context.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < slides.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == index ? 28 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: i == index ? AppColors.primary : context.fade(.2),
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: SizedBox(
                  width: double.infinity,
                  child: GradientButton(
                    label: index == slides.length - 1 ? 'Get Started' : 'Next',
                    onTap: _next,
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

/// Three posters fanned out in 3D that react to the page swipe.
class _Fan extends StatelessWidget {
  const _Fan({required this.pages, required this.page});

  final PageController pages;
  final int page;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pages,
      builder: (_, _) {
        final current = pages.hasClients && pages.position.haveDimensions
            ? pages.page ?? 0.0
            : page.toDouble();
        final d = current - page;
        return LayoutBuilder(builder: (_, box) {
          final h = math.min(box.maxHeight * .75, 300.0);
          final w = h * .66;
          Widget card(int slot) {
            final movie = catalog[(page * 3 + slot + 1) % catalog.length];
            return Transform.translate(
              offset: Offset(slot * w * .62 - d * 90 * (slot + 2), slot.abs() * 22),
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, .0018)
                  ..rotateY(-slot * .5 + d * .8)
                  ..rotateZ(slot * .08),
                child: SizedBox(
                  width: slot == 0 ? w : w * .82,
                  height: slot == 0 ? h : h * .82,
                  child: Artwork(movie, showTitle: true),
                ),
              ),
            );
          }

          return Stack(
            alignment: Alignment.center,
            children: [card(-1), card(1), card(0)],
          );
        });
      },
    );
  }
}
