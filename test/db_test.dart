import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:project11/data/accounts.dart';
import 'package:project11/data/app_state.dart';
import 'package:project11/data/local_db.dart';
import 'package:project11/data/movie.dart';
import 'package:project11/data/network.dart';

import 'fakes.dart';

Movie movie(String id) => catalog.firstWhere((m) => m.id == id);

void main() {
  sqfliteFfiInit();
  late Directory folder;
  late FakeNetwork network;
  late FakeNotifier notifier;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('lumora_state');
    network = FakeNetwork(Connection.none);
    notifier = FakeNotifier();
  });
  tearDown(() => folder.delete(recursive: true));

  /// A cold start of the app on the same device.
  Future<AppState> launch() async => AppState(
        accounts: await Accounts.open(factory: databaseFactoryFfi, folder: folder.path),
        openDb: (name) =>
            LocalDb.open(name, factory: databaseFactoryFfi, folder: folder.path),
        offlineRoot: folder.path,
        notifier: notifier,
        network: network,
      );

  Future<void> quit(AppState state) async {
    final session = state.accounts.setting('session')!;
    await state.leave();
    await state.accounts.setSetting('session', session); // quitting is not signing out
    await state.accounts.close();
    state.dispose();
  }

  test('sign up, wrong password, duplicate email, sign in', () async {
    final accounts = Accounts.inMemory();
    final made = await accounts.signUp('Asha', 'Asha@mail.test', 'secret1');
    expect(made!.hash, isNot(contains('secret1')));
    expect(await accounts.signUp('Other', 'asha@mail.test', 'secret2'), isNull);
    expect(await accounts.signIn('asha@mail.test', 'wrong'), isNull);
    expect((await accounts.signIn(' ASHA@mail.test', 'secret1'))!.name, 'Asha');
  });

  test('a session, its settings and lists survive a restart', () async {
    var state = await launch();
    expect(await state.resume(), isFalse, reason: 'nobody has signed in yet');
    await state.enter(await state.accounts.signUp('Asha', 'a@mail.test', 'secret1'));
    expect(state.watchlist, isEmpty, reason: 'no demo data');
    expect(state.continueWatching, isEmpty);
    state.setDarkMode(true);
    state.toggleWatchlist('dune');
    state.watch('gate', .5);
    state.watch('tide', .2);
    state.watch('gate', .6);
    state.watch('ember', 1);
    await state.setPin('4321');
    state.update(() => state.plan = Plan.premium);
    final at = DateTime.now().add(const Duration(days: 1));
    expect(await state.remind(movie('orbit'), at), isTrue);
    await quit(state);

    state = await launch();
    expect(await state.resume(), isTrue);
    expect(state.userName, 'Asha');
    expect(state.darkMode.value, isTrue);
    expect(state.watchlist, {'dune'});
    expect(state.continueWatching.map((m) => m.id), ['gate', 'tide'],
        reason: 'most recent first, finished titles left out');
    expect(state.plan, Plan.premium);
    expect(await state.checkPin('4321'), isTrue);
    expect(await state.checkPin('1234'), isFalse);
    expect(state.reminders['orbit']!.millisecondsSinceEpoch, at.millisecondsSinceEpoch);
    await quit(state);
  });

  test('users do not see each other\'s lists', () async {
    final state = await launch();
    await state.enter(await state.accounts.signUp('A', 'a@mail.test', 'secret1'));
    state.toggleWatchlist('dune');
    state.update(() => state.plan = Plan.premium);
    await state.enter(null);
    expect(state.watchlist, isEmpty);
    expect(state.plan, Plan.free);
    await state.enter(await state.accounts.signIn('a@mail.test', 'secret1'));
    expect(state.watchlist, {'dune'});
    await quit(state);
  });

  test('downloads respect Wi-Fi only and the plan limit', () async {
    final state = await launch();
    await state.enter(null);
    state.startDownload('ember');
    expect(state.isWaiting('ember'), isTrue);
    expect(state.waitingLabel, 'Waiting for network');
    network.become(Connection.mobile);
    expect(state.isWaiting('ember'), isTrue);
    expect(state.waitingLabel, 'Waiting for Wi-Fi');
    state.startDownload('dune');
    state.startDownload('paper');
    expect(state.downloads.keys, ['ember', 'dune'], reason: 'the free plan keeps two');
    state.removeDownload('ember');
    state.removeDownload('dune');
    await quit(state);
  });

  test('quality follows the choice, the connection and the plan', () async {
    final state = await launch();
    await state.enter(null);
    network.become(Connection.mobile);
    expect(state.heightFor(movie('orbit')), 480);
    network.become(Connection.unmetered);
    expect(state.heightFor(movie('orbit')), 720);
    state.update(() => state.quality = Quality.fullHd);
    expect(state.heightFor(movie('orbit')), 720, reason: 'free stops at 720p');
    state.update(() => state.plan = Plan.premium);
    expect(state.heightFor(movie('orbit')), 1080);
    state.update(() => state.quality = Quality.sd);
    expect(state.heightFor(movie('orbit')), 480);
    expect(state.locked(movie('orbit')), isFalse);
    await quit(state);
  });

  test('alerts are planned weekly, and stop when switched off', () async {
    final state = await launch();
    await state.enter(null);
    await state.setAlerts(newReleases: true);
    final fridays = [for (var i = 100; i < 104; i++) notifier.planned[i]!];
    expect(fridays.every((p) => p.at.weekday == DateTime.friday && p.at.hour == 19), isTrue);
    expect(fridays.every((p) => p.at.isAfter(DateTime.now())), isTrue);
    expect(fridays.map((p) => p.movie).toSet().length, greaterThan(1));

    await state.setAlerts(newReleases: false);
    expect(notifier.planned.keys.where((id) => id < 200), isEmpty);
    expect(state.feed.any((f) => f.kind == 'New release'), isFalse);

    expect(state.unread, greaterThan(0));
    state.markFeedSeen();
    expect(state.unread, 0);

    notifier.allowed = false;
    expect(await state.setAlerts(newReleases: true), isFalse);
    expect(state.newReleases, isFalse);
    expect(await state.remind(movie('orbit'), DateTime(2100)), isFalse);
    expect(state.reminders, isEmpty);
    await quit(state);
  });

  test('kids mode hides titles above 7 everywhere', () async {
    final state = await launch();
    await state.enter(null);
    state.toggleWatchlist('static');
    state.watch('static', .5);
    state.setKidsMode(true);
    final shown = [
      ...state.visible,
      ...state.recommended,
      ...state.releases,
      ...state.continueWatching,
      ...state.byIds(state.watchlist),
      ...state.feed.map((f) => f.movie),
    ];
    expect(shown, isNotEmpty);
    expect(shown.every((m) => m.age <= 7), isTrue);
    await quit(state);
  });
}
