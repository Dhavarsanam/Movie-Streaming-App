import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/transitions.dart';
import '../data/app_state.dart';
import '../data/movie.dart';
import '../screens/detail.dart';
import '../screens/player.dart';
import '../screens/subscription.dart';
import 'effects.dart';
import 'poster.dart';

void openDetail(BuildContext context, Movie movie, String heroTag) =>
    Navigator.of(context).push(cinematicRoute(DetailScreen(movie: movie, heroTag: heroTag)));

/// Premium titles need a plan, wherever playback is started from.
void playMovie(BuildContext context, Movie movie) {
  final locked = AppScope.of(context).locked(movie);
  Navigator.of(context).push(cinematicRoute(
      locked ? const SubscriptionScreen() : PlayerScreen(movie: movie)));
}

void toast(BuildContext context, String message) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(message)));

class GradientButton extends StatelessWidget {
  const GradientButton({super.key, required this.label, required this.onTap, this.icon});

  final String label;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          gradient: AppColors.gradient,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: .4),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, color: Colors.white), const SizedBox(width: 8)],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks a yes or no question. Dismissing it counts as no.
Future<bool> confirm(BuildContext context, String question, String action,
        {String keep = 'Keep'}) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        content: Text(question),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: Text(keep)),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(action)),
        ],
      ),
    ) ??
    false;

/// Back button that stays readable on top of artwork.
class RoundBackButton extends StatelessWidget {
  const RoundBackButton({super.key});

  @override
  Widget build(BuildContext context) => CircleAvatar(
        backgroundColor: context.bg.withValues(alpha: .7),
        child: BackButton(color: context.ink),
      );
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.icon, this.selected = false, this.onTap});

  final String text;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pill = AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: selected ? AppColors.gradient : null,
        color: selected ? null : context.fade(.07),
      ),
      // Centres the label when a list stretches the pill, and hugs it otherwise.
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15, color: AppColors.gold),
              const SizedBox(width: 4),
            ],
            Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : context.ink,
              ),
            ),
          ],
        ),
      ),
    );
    return onTap == null ? pill : Pressable(onTap: onTap!, child: pill);
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 14),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 18,
              decoration: BoxDecoration(
                gradient: AppColors.gradient,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      );
}

/// Horizontal poster shelf. Cards rotate in 3D as they approach the edges.
class PosterRail extends StatefulWidget {
  const PosterRail({super.key, required this.title, required this.movies});

  final String title;
  final List<Movie> movies;

  @override
  State<PosterRail> createState() => _PosterRailState();
}

class _PosterRailState extends State<PosterRail> {
  static const cardWidth = 128.0, gap = 14.0;
  final controller = ScrollController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.movies.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(widget.title),
        SizedBox(
          height: 188,
          child: LayoutBuilder(
            builder: (_, box) => ListView.separated(
              controller: controller,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: widget.movies.length,
              separatorBuilder: (_, _) => const SizedBox(width: gap),
              itemBuilder: (context, i) {
                final movie = widget.movies[i];
                final tag = '${widget.title}-${movie.id}';
                return AnimatedBuilder(
                  animation: controller,
                  builder: (_, child) {
                    final offset = controller.hasClients ? controller.offset : 0.0;
                    final center = 20 + i * (cardWidth + gap) + cardWidth / 2 - offset;
                    final d = (center / box.maxWidth * 2 - 1).clamp(-1.4, 1.4);
                    final edge = d.abs() < .45 ? 0.0 : d - d.sign * .45;
                    return Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, .0016)
                        ..rotateY(edge * .55),
                      child: child,
                    );
                  },
                  child: Pressable(
                    onTap: () => openDetail(context, movie, tag),
                    child: SizedBox(
                      width: cardWidth,
                      child: Hero(tag: tag, child: Artwork(movie, showTitle: true)),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: context.muted),
            const SizedBox(height: 12),
            Text(text,
                textAlign: TextAlign.center, style: TextStyle(color: context.muted)),
          ],
        ),
      );
}
