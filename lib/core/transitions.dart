import 'package:flutter/material.dart';

/// Fade, scale and slide page transition used across the app.
Route<T> cinematicRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 650),
      reverseTransitionDuration: const Duration(milliseconds: 420),
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (_, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, .06), end: Offset.zero)
                .animate(curved),
            child: ScaleTransition(
              scale: Tween(begin: .95, end: 1.0).animate(curved),
              child: child,
            ),
          ),
        );
      },
    );
