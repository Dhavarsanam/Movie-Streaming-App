import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/transitions.dart';
import '../data/app_state.dart';
import '../screens/subscription.dart';

/// Lets the user pick a quality. Sizes above the plan lead to the plans.
/// [heights] limits the list to what a title offers.
Future<void> showQualitySheet(
  BuildContext context, {
  Iterable<int>? heights,
  VoidCallback? onUpgrade,
  required void Function(Quality) onPicked,
}) {
  final state = AppScope.of(context);
  final theme = Theme.of(context);
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: theme.colorScheme.surface,
    showDragHandle: true,
    builder: (sheet) => Theme(
      data: theme,
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final q in Quality.values)
                if (q == Quality.auto || heights == null || heights.contains(q.height))
                  ListTile(
                    title: Text(q.label),
                    subtitle: q == Quality.auto ? const Text('Follows your connection') : null,
                    trailing: q.height > state.plan.maxHeight
                        ? const Icon(Icons.lock_rounded, semanticLabel: 'Needs a higher plan')
                        : state.quality == q
                            ? const Icon(Icons.check_circle, color: AppColors.primary)
                            : null,
                    onTap: () {
                      Navigator.pop(sheet);
                      if (q.height > state.plan.maxHeight) {
                        onUpgrade?.call();
                        Navigator.of(context).push(cinematicRoute(const SubscriptionScreen()));
                      } else {
                        onPicked(q);
                      }
                    },
                  ),
            ],
          ),
        ),
      ),
    ),
  );
}
