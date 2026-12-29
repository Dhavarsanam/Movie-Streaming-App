import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/transitions.dart';
import '../data/app_state.dart';
import '../data/movie.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';
import '../widgets/poster.dart';
import '../widgets/reminder.dart';
import 'subscription.dart';

class DetailScreen extends StatelessWidget {
  const DetailScreen({super.key, required this.movie, required this.heroTag});

  final Movie movie;
  final String heroTag;

  Future<void> _download(BuildContext context, AppState state) async {
    final progress = state.downloads[movie.id];
    if (progress != null) {
      final done = progress == 1;
      if (await confirm(
          context,
          done ? 'Remove ${movie.title} from downloads?' : 'Stop this download?',
          done ? 'Remove' : 'Stop')) {
        state.removeDownload(movie.id);
      }
    } else if (state.locked(movie)) {
      Navigator.of(context).push(cinematicRoute(const SubscriptionScreen()));
    } else if (state.downloadsFull) {
      toast(context,
          'The ${state.plan.label} plan keeps ${state.plan.maxDownloads} downloads. Remove one or upgrade.');
    } else {
      state.startDownload(movie.id);
      if (state.isWaiting(movie.id)) toast(context, state.waitingLabel);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final saved = state.watchlist.contains(movie.id);
    final download = state.downloads[movie.id];
    final locked = state.locked(movie);
    final reminder = state.reminderFor(movie.id);
    final similar = state.visible
        .where((m) => m.id != movie.id && m.genres.any(movie.genres.contains))
        .toList();

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 400,
            pinned: true,
            stretch: true,
            backgroundColor: context.bg,
            leadingWidth: 60,
            leading: const Align(
              alignment: Alignment.centerRight,
              child: RoundBackButton(),
            ),
            flexibleSpace: FlexibleSpaceBar(
              stretchModes: const [StretchMode.zoomBackground],
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(tag: heroTag, child: Artwork(movie, radius: 0)),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        // The top tint keeps the status bar readable.
                        stops: const [0, .25, .5, 1],
                        colors: [
                          context.bg.withValues(alpha: .6),
                          context.bg.withValues(alpha: 0),
                          context.bg.withValues(alpha: 0),
                          context.bg,
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Reveal(
                    child: Text(movie.title,
                        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
                  ),
                  const SizedBox(height: 10),
                  Reveal(
                    order: 1,
                    child: Wrap(spacing: 8, runSpacing: 8, children: [
                      Pill('${movie.rating}', icon: Icons.star_rounded),
                      Pill('${movie.year}'),
                      Pill(movie.duration),
                      Pill(movie.age == 0 ? 'All ages' : '${movie.age}+'),
                      const Pill('HD'),
                      if (movie.premium) const Pill('PREMIUM', selected: true),
                    ]),
                  ),
                  const SizedBox(height: 18),
                  Reveal(
                    order: 2,
                    child: SizedBox(
                      width: double.infinity,
                      child: GradientButton(
                        label: locked
                            ? 'Unlock with a plan'
                            : state.finished(movie.id)
                                ? 'Play again'
                                : state.history.containsKey(movie.id)
                                    ? 'Resume'
                                    : 'Play',
                        icon: locked ? Icons.lock_rounded : Icons.play_arrow_rounded,
                        onTap: () => playMovie(context, movie),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Reveal(
                    order: 3,
                    child: Row(
                      spacing: 10,
                      children: [
                        _Action(
                          icon: saved ? Icons.bookmark_rounded : Icons.bookmark_add_outlined,
                          label: saved ? 'Saved' : 'Watchlist',
                          onTap: () => state.toggleWatchlist(movie.id),
                        ),
                        if (state.canDownload)
                          _Action(
                            icon: download == 1
                                ? Icons.download_done_rounded
                                : Icons.download_rounded,
                            label: download == null
                                ? 'Download'
                                : download == 1
                                    ? 'Downloaded'
                                    : state.isWaiting(movie.id)
                                        ? 'Waiting'
                                        : '${(download * 100).round()}%',
                            onTap: () => _download(context, state),
                          ),
                        if (state.canRemind)
                          _Action(
                            icon: reminder == null
                                ? Icons.notification_add_outlined
                                : Icons.notifications_active_rounded,
                            label: reminder == null ? 'Remind me' : 'Reminder on',
                            onTap: () => showReminderSheet(context, movie),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Reveal(
                    order: 4,
                    child: Text(movie.synopsis,
                        style: TextStyle(height: 1.6, color: context.fade(.75))),
                  ),
                ],
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SectionTitle('Cast')),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 92,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                children: [
                  for (final (i, name) in movie.cast.indexed)
                    SizedBox(
                      width: 92,
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 30,
                            backgroundColor:
                                Color.lerp(movie.accent, movie.colors[0], i * .25),
                            child: Text(name[0],
                                style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white)),
                          ),
                          const SizedBox(height: 6),
                          Text(name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(child: PosterRail(title: 'More like this', movies: similar)),
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Pressable(
          onTap: onTap,
          child: Glass(
            radius: 16,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                    child: Icon(icon, key: ValueKey(icon)),
                  ),
                  const SizedBox(height: 4),
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
          ),
        ),
      );
}
