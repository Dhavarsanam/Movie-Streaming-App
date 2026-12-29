import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/app_state.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';
import '../widgets/poster.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool marked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.of(context);
    if (marked) return;
    marked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => state.markFeedSeen());
  }

  @override
  Widget build(BuildContext context) {
    final items = AppScope.of(context).feed;
    return Scaffold(
      appBar: AppBar(
        leadingWidth: 72,
        leading: const Center(child: RoundBackButton()),
        titleSpacing: 0,
        title: const Text('Notifications'),
      ),
      body: items.isEmpty
          ? const EmptyState(icon: Icons.notifications_off_outlined, text: 'All caught up')
          : ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final (key: _, :kind, movie: m) = items[i];
                final tag = 'note-$i';
                return Reveal(
                  order: i,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Pressable(
                      onTap: () => openDetail(context, m, tag),
                      child: Glass(
                        padding: const EdgeInsets.all(10),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 60,
                              height: 60,
                              child: Hero(tag: tag, child: Artwork(m, radius: 12)),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(kind,
                                      style: TextStyle(
                                          fontSize: 11, color: context.accentText)),
                                  Text(m.title,
                                      style: const TextStyle(fontWeight: FontWeight.w800)),
                                  Text(m.tagline,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 12, color: context.muted)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
