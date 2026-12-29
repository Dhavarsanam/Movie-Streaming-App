import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/transitions.dart';
import '../data/app_state.dart';
import '../data/movie.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';
import '../widgets/poster.dart';
import 'notifications.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  MediaType? filter;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final list = state.visible.where((m) => filter == null || m.type == filter).toList();

    return LayoutBuilder(builder: (context, box) {
      return CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: SafeArea(bottom: false, child: _Header(name: state.userName)),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 3),
                children: [
                  for (final (label, type) in const [
                    ('All', null),
                    ('Movies', MediaType.movie),
                    ('Series', MediaType.series),
                    ('Documentaries', MediaType.documentary),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Pill(label,
                          selected: filter == type,
                          onTap: () => setState(() => filter = type)),
                    ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: list.isEmpty
                ? const SizedBox(
                    height: 260,
                    child: EmptyState(
                        icon: Icons.movie_outlined,
                        text: 'Nothing here with kids mode on'),
                  )
                : HeroCarousel(
                    key: ValueKey('$filter-${state.kidsMode}'),
                    movies: list.take(5).toList(),
                  ),
          ),
          SliverToBoxAdapter(child: _ContinueRail(movies: state.continueWatching)),
          SliverToBoxAdapter(
            child: PosterRail(title: 'Recommended for you', movies: state.recommended),
          ),
          if (list.length >= 3) ...[
            const SliverToBoxAdapter(child: SectionTitle('Scroll into the story')),
            SliverPersistentHeader(
              delegate: CinematicScrollDelegate(
                movies: list.take(3).toList(),
                viewport: box.maxHeight,
              ),
            ),
          ],
          SliverToBoxAdapter(
            child: _TopRanked(
              movies: [...list]..sort((a, b) => b.rating.compareTo(a.rating)),
            ),
          ),
          SliverToBoxAdapter(
            child: PosterRail(
              title: 'New releases',
              movies: state.releases.where(list.contains).toList(),
            ),
          ),
          SliverToBoxAdapter(child: PosterRail(title: 'Explore the library', movies: list)),
          const SliverToBoxAdapter(child: SizedBox(height: 120)),
        ],
      );
    });
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Hello, $name',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: context.muted)),
                  const Text('What will you watch?',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
            IconButton(
              tooltip: context.isDark ? 'White theme' : 'Black theme',
              onPressed: () => AppScope.of(context).setDarkMode(!context.isDark),
              icon: Icon(context.isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
            ),
            IconButton.filledTonal(
              tooltip: 'Notifications',
              onPressed: () =>
                  Navigator.of(context).push(cinematicRoute(const NotificationsScreen())),
              icon: Badge.count(
                count: AppScope.of(context).unread,
                isLabelVisible: AppScope.of(context).unread > 0,
                child: const Icon(Icons.notifications_none_rounded),
              ),
            ),
          ],
        ),
      );
}

/// Coverflow style 3D hero with a colour glow that follows the active title.
class HeroCarousel extends StatefulWidget {
  const HeroCarousel({super.key, required this.movies});

  final List<Movie> movies;

  @override
  State<HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<HeroCarousel> {
  final controller = PageController(viewportFraction: .74);
  int index = 0;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final movie = widget.movies[math.min(index, widget.movies.length - 1)];
    return Column(
      children: [
        const SizedBox(height: 16),
        AnimatedContainer(
          duration: const Duration(milliseconds: 600),
          height: 400,
          decoration: BoxDecoration(
            gradient: RadialGradient(
              colors: [
                movie.accent.withValues(alpha: .35),
                movie.accent.withValues(alpha: 0),
              ],
              radius: .5,
            ),
          ),
          child: PageView.builder(
            controller: controller,
            clipBehavior: Clip.none,
            itemCount: widget.movies.length,
            onPageChanged: (i) => setState(() => index = i),
            itemBuilder: (_, i) => AnimatedBuilder(
              animation: controller,
              builder: (context, child) {
                final page = controller.position.haveDimensions
                    ? controller.page ?? 0.0
                    : 0.0;
                final d = (page - i).clamp(-1.0, 1.0);
                return Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, .0014)
                    ..rotateY(d * .7),
                  child: Transform.scale(
                    scale: 1 - d.abs() * .14,
                    child: Opacity(opacity: 1 - d.abs() * .35, child: child),
                  ),
                );
              },
              child: _HeroCard(movie: widget.movies[i]),
            ),
          ),
        ),
        const SizedBox(height: 14),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          child: Text(
            movie.tagline,
            key: ValueKey(movie.id),
            textAlign: TextAlign.center,
            style: TextStyle(color: context.muted, fontStyle: FontStyle.italic),
          ),
        ),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.movie});

  final Movie movie;

  @override
  Widget build(BuildContext context) {
    final tag = 'hero-${movie.id}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Tilt3D(
        child: Pressable(
          onTap: () => openDetail(context, movie, tag),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Hero(tag: tag, child: Artwork(movie, radius: 24)),
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white24),
                  gradient: const LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black],
                  ),
                ),
              ),
              Positioned(
                left: 18,
                right: 18,
                bottom: 18,
                child: Column(
                  children: [
                    Text(
                      movie.title.toUpperCase(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 26,
                        height: 1.05,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.star_rounded, size: 15, color: AppColors.gold),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            '${movie.rating}  •  ${movie.genres.join(' / ')}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: Colors.white70),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    GradientButton(
                      label: 'Details',
                      icon: Icons.info_outline_rounded,
                      onTap: () => openDetail(context, movie, tag),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Scroll-driven "product film": the scene stays fixed while scrolling flips,
/// zooms and swaps titles, then releases into the rest of the page.
class CinematicScrollDelegate extends SliverPersistentHeaderDelegate {
  CinematicScrollDelegate({required this.movies, required this.viewport});

  final List<Movie> movies;
  final double viewport;

  @override
  double get minExtent => viewport;

  @override
  double get maxExtent => viewport * (1 + movies.length * .8);

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final progress = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    final position = progress * (movies.length - 1);
    final i = position.round();
    final d = position - i; // -0.5 .. 0.5 around the active title
    final movie = movies[i];
    final posterHeight = math.min(viewport * .48, 380.0);
    // Poster and text (about 150 high) centred above the navigation bar.
    final top = math.max(24.0, (viewport - 90 - posterHeight - 150) / 2);

    return Align(
      alignment: Alignment.topCenter,
      child: SizedBox(
        height: viewport,
        width: double.infinity,
        child: ClipRect(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: Opacity(
                  opacity: .35,
                  child: Transform.scale(
                    scale: 1.15 + d.abs() * .5,
                    child: Artwork(movie, radius: 0),
                  ),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [context.bg, context.bg.withValues(alpha: 0), context.bg],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: top - 24,
                child: Text(
                  '0${i + 1}',
                  style: TextStyle(
                    fontSize: 110,
                    fontWeight: FontWeight.w900,
                    color: context.fade(.08),
                  ),
                ),
              ),
              Positioned(
                top: top,
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, .0016)
                    ..rotateY(d * math.pi * .9)
                    ..rotateX(-d.abs() * .35),
                  child: Transform.scale(
                    scale: 1 - d.abs() * .45,
                    child: Pressable(
                      onTap: () => openDetail(context, movie, 'film-${movie.id}'),
                      child: Container(
                        height: posterHeight,
                        width: posterHeight * .68,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: movie.accent.withValues(alpha: .6),
                              blurRadius: 60,
                              spreadRadius: -6,
                              offset: const Offset(0, 24),
                            ),
                          ],
                        ),
                        child: Hero(
                          tag: 'film-${movie.id}',
                          child: Artwork(movie, showTitle: true, radius: 20),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 28,
                right: 28,
                top: top + posterHeight + 24,
                // Stops above the floating navigation bar.
                bottom: 0,
                child: Opacity(
                  opacity: (1 - d.abs() * 2.2).clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(0, -d * 70),
                    child: Column(
                      children: [
                        Text(movie.tagline,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 8),
                        Flexible(
                          child: Text(movie.synopsis,
                              textAlign: TextAlign.center,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: context.muted, height: 1.4)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 14,
                top: top + (posterHeight - 120) / 2,
                child: Container(
                  width: 4,
                  height: 120,
                  alignment: Alignment.topCenter,
                  decoration: BoxDecoration(
                    color: context.fade(.12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Container(
                    width: 4,
                    height: 120 * math.max(.08, progress),
                    decoration: BoxDecoration(
                      gradient: AppColors.gradient,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(CinematicScrollDelegate old) =>
      old.viewport != viewport ||
      old.movies.map((m) => m.id).join() != movies.map((m) => m.id).join();
}

class _ContinueRail extends StatelessWidget {
  const _ContinueRail({required this.movies});

  final List<Movie> movies;

  @override
  Widget build(BuildContext context) {
    if (movies.isEmpty) return const SizedBox.shrink();
    final history = AppScope.of(context).history;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Continue watching'),
        SizedBox(
          height: 140,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: movies.length,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (context, i) {
              final m = movies[i];
              return Pressable(
                onTap: () => playMovie(context, m),
                child: SizedBox(
                  width: 220,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Artwork(m, showTitle: true),
                      const Center(
                        child: Glass(
                          radius: 30,
                          padding: EdgeInsets.all(8),
                          child: Icon(Icons.play_arrow_rounded),
                        ),
                      ),
                      Positioned(
                        left: 10,
                        right: 10,
                        bottom: 4,
                        child: LinearProgressIndicator(
                          value: history[m.id],
                          minHeight: 3,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _TopRanked extends StatelessWidget {
  const _TopRanked({required this.movies});

  final List<Movie> movies;

  @override
  Widget build(BuildContext context) {
    if (movies.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Top rated'),
        SizedBox(
          height: 170,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: math.min(5, movies.length),
            itemBuilder: (context, i) {
              final m = movies[i];
              return Pressable(
                onTap: () => openDetail(context, m, 'top-${m.id}'),
                child: SizedBox(
                  width: 168,
                  child: Stack(
                    children: [
                      Positioned(
                        left: 4,
                        bottom: -12,
                        child: ShaderMask(
                          shaderCallback: (r) => AppColors.gradient.createShader(r),
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                                fontSize: 112,
                                fontWeight: FontWeight.w900,
                                color: Colors.white),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 6,
                        top: 0,
                        bottom: 0,
                        width: 112,
                        child: Hero(tag: 'top-${m.id}', child: Artwork(m, showTitle: true)),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
