import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/transitions.dart';
import '../data/app_state.dart';
import '../widgets/common.dart';
import '../widgets/effects.dart';
import '../widgets/quality_sheet.dart';
import '../widgets/secrets.dart';
import 'auth.dart';
import 'subscription.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Widget _group(String title, List<Widget> children) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(title),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Glass(
              child: Material(
                type: MaterialType.transparency,
                child: Column(children: children),
              ),
            ),
          ),
        ],
      );

  /// Turning kids mode on needs a PIN to exist; turning it off needs the PIN.
  Future<void> _setKidsMode(BuildContext context, AppState state, bool on) async {
    final allowed = !on
        ? await confirmPin(context, state)
        : state.hasPin || await createPin(context, state);
    if (allowed) state.setKidsMode(on);
  }

  Future<void> _changePin(BuildContext context, AppState state) async {
    if (!await confirmPin(context, state) || !context.mounted) return;
    if (await createPin(context, state) && context.mounted) toast(context, 'PIN changed');
  }

  Future<void> _alerts(BuildContext context, Future<bool> change) async {
    if (!await change && context.mounted) {
      toast(context, 'Allow notifications for Lumora in system settings first');
    }
  }

  Future<void> _signOut(BuildContext context, AppState state) async {
    // Otherwise a child could leave kids mode by signing out.
    if (state.kidsMode && !await confirmPin(context, state)) return;
    if (!context.mounted) return;
    final navigator = Navigator.of(context);
    await state.leave();
    navigator.pushAndRemoveUntil(cinematicRoute(const AuthScreen()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final guest = state.account == null;
    return Aurora(
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(top: 24, bottom: 120),
          children: [
            Center(
              child: CircleAvatar(
                radius: 46,
                backgroundColor: AppColors.violet,
                child: Text(
                  state.userName.characters.first.toUpperCase(),
                  style: const TextStyle(
                      fontSize: 36, fontWeight: FontWeight.w900, color: Colors.white),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  Text(state.userName,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  if (!guest)
                    Text(state.account!.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: context.muted)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: GradientButton(
                label: state.plan == Plan.free
                    ? 'Upgrade your plan'
                    : '${state.plan.label} plan',
                icon: Icons.workspace_premium_rounded,
                onTap: () =>
                    Navigator.of(context).push(cinematicRoute(const SubscriptionScreen())),
              ),
            ),
            _group('Appearance', [
              SwitchListTile(
                secondary: const Icon(Icons.dark_mode_outlined),
                title: const Text('Black theme'),
                value: context.isDark,
                onChanged: state.setDarkMode,
              ),
            ]),
            _group('Playback', [
              ListTile(
                leading: const Icon(Icons.hd_outlined),
                title: const Text('Quality'),
                subtitle: Text(state.quality.label),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showQualitySheet(
                  context,
                  onPicked: (q) => state.update(() => state.quality = q),
                ),
              ),
              if (state.canDownload)
                SwitchListTile(
                  secondary: const Icon(Icons.wifi_rounded),
                  title: const Text('Download on Wi-Fi only'),
                  value: state.wifiOnly,
                  onChanged: (v) => state.update(() => state.wifiOnly = v),
                ),
            ]),
            _group('Notifications', [
              SwitchListTile(
                secondary: const Icon(Icons.new_releases_outlined),
                title: const Text('New releases'),
                subtitle: state.canRemind ? const Text('Friday evenings') : null,
                value: state.newReleases,
                onChanged: (v) => _alerts(context, state.setAlerts(newReleases: v)),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.auto_awesome_outlined),
                title: const Text('Recommendations'),
                subtitle: state.canRemind ? const Text('Sunday evenings') : null,
                value: state.picks,
                onChanged: (v) => _alerts(context, state.setAlerts(picks: v)),
              ),
            ]),
            _group('Family', [
              SwitchListTile(
                secondary: const Icon(Icons.child_care_rounded),
                title: const Text('Kids mode'),
                subtitle: const Text('Only titles for age 7 and under'),
                value: state.kidsMode,
                onChanged: (v) => _setKidsMode(context, state, v),
              ),
              if (state.hasPin)
                ListTile(
                  leading: const Icon(Icons.pin_outlined),
                  title: const Text('Change PIN'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _changePin(context, state),
                ),
            ]),
            const SizedBox(height: 20),
            TextButton.icon(
              onPressed: () => _signOut(context, state),
              icon: Icon(guest ? Icons.login_rounded : Icons.logout_rounded),
              label: Text(guest ? 'Sign in or create account' : 'Sign out'),
            ),
          ],
        ),
      ),
    );
  }
}
