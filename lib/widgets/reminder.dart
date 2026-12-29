import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../data/movie.dart';
import 'common.dart';

String _when(BuildContext context, DateTime at) {
  final format = MaterialLocalizations.of(context);
  return '${format.formatMediumDate(at)}, ${format.formatTimeOfDay(TimeOfDay.fromDateTime(at))}';
}

/// Lets the user pick when to be notified about [movie].
void showReminderSheet(BuildContext context, Movie movie) {
  final state = AppScope.of(context);
  final current = state.reminderFor(movie.id);
  final now = DateTime.now();
  final tonight = DateTime(now.year, now.month, now.day, 20);

  Future<void> save(DateTime at) async {
    if (!at.isAfter(DateTime.now())) {
      toast(context, 'Choose a time in the future');
      return;
    }
    final notifier = state.notifier!;
    if (!await notifier.canBeExact() && context.mounted) {
      final open = await confirm(
        context,
        'Android may deliver this reminder up to an hour late. '
        'Allow alarms for Lumora to get it on time?',
        'Open settings',
        keep: 'Not now',
      );
      if (open) await notifier.askExact();
    }
    final allowed = await state.remind(movie, at);
    if (!context.mounted) return;
    toast(
        context,
        allowed
            ? 'Reminder set for ${_when(context, at)}'
            : 'Allow notifications for Lumora in system settings first');
  }

  Future<void> pick() async {
    final day = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (day == null || !context.mounted) return;
    final time = await showTimePicker(
        context: context, initialTime: const TimeOfDay(hour: 20, minute: 0));
    if (time == null || !context.mounted) return;
    await save(DateTime(day.year, day.month, day.day, time.hour, time.minute));
  }

  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) {
      Widget option(IconData icon, String label, VoidCallback action, [String? detail]) =>
          ListTile(
            leading: Icon(icon),
            title: Text(label),
            subtitle: detail == null ? null : Text(detail),
            onTap: () {
              Navigator.pop(sheet);
              action();
            },
          );
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (current != null)
                option(Icons.notifications_off_outlined, 'Turn off reminder',
                    () => state.cancelReminder(movie.id), _when(context, current)),
              option(Icons.schedule_rounded, 'In 1 hour',
                  () => save(now.add(const Duration(hours: 1)))),
              if (tonight.isAfter(now))
                option(Icons.nightlight_outlined, 'Tonight at 8 PM', () => save(tonight)),
              option(Icons.today_rounded, 'Tomorrow at 8 PM',
                  () => save(DateTime(now.year, now.month, now.day + 1, 20))),
              option(Icons.edit_calendar_outlined, 'Pick a date and time', pick),
            ],
          ),
        ),
      );
    },
  );
}
