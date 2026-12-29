import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/app_state.dart';
import '../data/movie.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';
import '../widgets/poster.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  bool offline = false;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final movies = state.byIds(offline ? state.downloads.keys : state.watchlist);

    return Aurora(
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                Pill('Watchlist',
                    selected: !offline, onTap: () => setState(() => offline = false)),
                if (state.canDownload)
                  Pill('Downloads',
                      selected: offline, onTap: () => setState(() => offline = true)),
              ],
            ),
            Expanded(
              child: movies.isEmpty
                  ? EmptyState(
                      icon: offline ? Icons.download_rounded : Icons.bookmark_border_rounded,
                      text: offline ? 'No downloads yet' : 'Your watchlist is empty',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
                      itemCount: movies.length,
                      itemBuilder: (context, i) => _Tile(
                        key: ValueKey('$offline-${movies[i].id}'),
                        movie: movies[i],
                        offline: offline,
                        order: i,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({super.key, required this.movie, required this.offline, required this.order});

  final Movie movie;
  final bool offline;
  final int order;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final progress = state.downloads[movie.id] ?? 0;
    final tag = 'lib-${movie.id}';
    void remove() =>
        offline ? state.removeDownload(movie.id) : state.toggleWatchlist(movie.id);
    // Deleting a file cannot be undone with a tap, unlike the watchlist.
    Future<bool> agreed() async =>
        !offline || await confirm(context, 'Remove ${movie.title} from downloads?', 'Remove');

    return Reveal(
      order: order,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Dismissible(
          key: ValueKey(tag),
          direction: DismissDirection.endToStart,
          confirmDismiss: (_) => agreed(),
          onDismissed: (_) => remove(),
          background: const Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: EdgeInsets.only(right: 20),
              child: Icon(Icons.delete_outline_rounded, color: AppColors.primary),
            ),
          ),
          child: Pressable(
            onTap: () => offline && progress == 1
                ? playMovie(context, movie)
                : openDetail(context, movie, tag),
            child: Glass(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  SizedBox(
                    width: 76,
                    height: 100,
                    child: Hero(tag: tag, child: Artwork(movie, radius: 14)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(movie.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text('${movie.year} • ${movie.duration}',
                            style: TextStyle(color: context.muted, fontSize: 12)),
                        if (offline) ...[
                          const SizedBox(height: 10),
                          LinearProgressIndicator(
                              value: progress, borderRadius: BorderRadius.circular(4)),
                          const SizedBox(height: 4),
                          Text(
                            progress == 1
                                ? 'Ready to watch offline'
                                : state.isWaiting(movie.id)
                                    ? state.waitingLabel
                                    : 'Downloading ${(progress * 100).round()}%',
                            style: TextStyle(fontSize: 11, color: context.accentText),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove',
                    onPressed: () async {
                      if (await agreed()) remove();
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
