import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';
import '../widgets/poster.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  String query = '';
  String genre = 'All';

  @override
  Widget build(BuildContext context) {
    final visible = AppScope.of(context).visible;
    final genres = ['All', ...{for (final m in visible) ...m.genres}];
    final active = genres.contains(genre) ? genre : 'All';
    final q = query.trim().toLowerCase();
    final results = visible.where((m) {
      final text = '${m.title} ${m.genres.join(' ')} ${m.cast.join(' ')}'.toLowerCase();
      return text.contains(q) && (active == 'All' || m.genres.contains(active));
    }).toList();

    return Aurora(
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Glass(
                radius: 18,
                child: Material(
                  type: MaterialType.transparency,
                  child: TextField(
                    onChanged: (v) => setState(() => query = v),
                    decoration: const InputDecoration(
                      hintText: 'Search titles, genres, cast',
                      prefixIcon: Icon(Icons.search_rounded),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  for (final g in genres)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Pill(g,
                          selected: g == active, onTap: () => setState(() => genre = g)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: results.isEmpty
                  ? const EmptyState(icon: Icons.search_off_rounded, text: 'No matches found')
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 220,
                        childAspectRatio: .68,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                      ),
                      itemCount: results.length,
                      itemBuilder: (context, i) {
                        final m = results[i];
                        final tag = 'search-${m.id}';
                        return Reveal(
                          key: ValueKey(m.id),
                          order: i,
                          child: Tilt3D(
                            radius: 18,
                            child: Pressable(
                              onTap: () => openDetail(context, m, tag),
                              child: Hero(tag: tag, child: Artwork(m, showTitle: true)),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
