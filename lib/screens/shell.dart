import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/app_state.dart';
import '../data/notifier.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';
import 'home.dart';
import 'library.dart';
import 'profile.dart';
import 'search.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  Notifier? notifier;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (notifier != null) return;
    final state = AppScope.of(context);
    notifier = state.notifier;
    notifier?.onOpen = _openMovie;
    final launched = notifier?.takeLaunchMovie();
    if (launched != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openMovie(launched));
    }
  }

  void _openMovie(String id) {
    if (!mounted) return;
    final movie = AppScope.of(context).byIds([id]).firstOrNull;
    if (movie != null) openDetail(context, movie, 'alert-$id');
  }

  @override
  void dispose() {
    notifier?.onOpen = null;
    super.dispose();
  }

  static const items = [
    ('Home', Icons.home_rounded),
    ('Search', Icons.search_rounded),
    ('My List', Icons.bookmark_rounded),
    ('Profile', Icons.person_rounded),
  ];
  static const screens = [
    HomeScreen(),
    SearchScreen(),
    LibraryScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          // All tabs stay alive; only the active one animates and takes input.
          for (var i = 0; i < screens.length; i++)
            Positioned.fill(
              child: IgnorePointer(
                ignoring: i != tab,
                child: ExcludeFocus(
                  excluding: i != tab,
                  child: ExcludeSemantics(
                    excluding: i != tab,
                    child: AnimatedOpacity(
                      opacity: i == tab ? 1 : 0,
                      duration: const Duration(milliseconds: 350),
                      child: AnimatedScale(
                        scale: i == tab ? 1 : .96,
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOutCubic,
                        child: TickerMode(
                          enabled: i == tab,
                          child: HeroMode(enabled: i == tab, child: screens[i]),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
          child: Glass(
            radius: 30,
            padding: const EdgeInsets.all(8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < items.length; i++)
                  // Only the open tab has a label, so only it may shrink.
                  Flexible(
                    flex: i == tab ? 1 : 0,
                    child: Pressable(
                      onTap: () => setState(() => tab = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOutCubic,
                        height: 44,
                        padding: EdgeInsets.symmetric(
                          horizontal: i == tab ? 16 : 12,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          gradient: i == tab ? AppColors.gradient : null,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              items[i].$2,
                              color: i == tab ? Colors.white : context.ink,
                              semanticLabel: items[i].$1,
                            ),
                            if (i == tab) ...[
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  items[i].$1,
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.fade,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ],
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
