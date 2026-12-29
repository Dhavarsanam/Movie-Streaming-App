import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../data/app_state.dart';

const _forgot = '\u0000forgot';

Future<String?> _ask(
  BuildContext context,
  String title, {
  String? error,
  bool pin = true,
  bool canForget = false,
}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _SecretDialog(title, error, pin, canForget),
    );

/// Asks for the parental PIN until it is right. Account holders who forgot it
/// can set a new one with their password. False when cancelled.
Future<bool> confirmPin(BuildContext context, AppState state) async {
  String? error;
  while (true) {
    if (!context.mounted) return false;
    final entry = await _ask(context, 'Enter parental PIN',
        error: error, canForget: state.account != null);
    if (entry == null) return false;
    if (entry != _forgot) {
      if (await state.checkPin(entry)) return true;
      error = 'Wrong PIN';
      continue;
    }
    if (!context.mounted) return false;
    final password = await _ask(context, 'Account password', pin: false);
    if (password == null) continue;
    if (!await state.accounts.verify(state.account!, password)) {
      error = 'Wrong password';
      continue;
    }
    return context.mounted && await createPin(context, state);
  }
}

/// Asks for a new PIN twice and saves it. False when cancelled.
Future<bool> createPin(BuildContext context, AppState state) async {
  String? error;
  while (true) {
    if (!context.mounted) return false;
    final first = await _ask(context, 'Choose a 4-digit PIN', error: error);
    if (first == null || !context.mounted) return false;
    final second = await _ask(context, 'Repeat the PIN');
    if (second == null) return false;
    if (first == second) {
      await state.setPin(first);
      return true;
    }
    error = 'The PINs did not match';
  }
}

class _SecretDialog extends StatefulWidget {
  const _SecretDialog(this.title, this.error, this.pin, this.canForget);

  final String title;
  final String? error;
  final bool pin, canForget;

  @override
  State<_SecretDialog> createState() => _SecretDialogState();
}

class _SecretDialogState extends State<_SecretDialog> {
  String value = '';

  bool get ok => widget.pin ? value.length == 4 : value.isNotEmpty;

  void _submit() {
    if (ok) Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              autofocus: true,
              obscureText: true,
              keyboardType: widget.pin ? TextInputType.number : TextInputType.visiblePassword,
              inputFormatters: [
                if (widget.pin) ...[
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
              ],
              decoration: InputDecoration(errorText: widget.error),
              onChanged: (v) => setState(() => value = v),
              onSubmitted: (_) => _submit(),
            ),
            if (widget.canForget)
              TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => Navigator.pop(context, _forgot),
                child: const Text('Forgot PIN?', style: TextStyle(color: AppColors.primary)),
              ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: ok ? _submit : null, child: const Text('Continue')),
        ],
      );
}
