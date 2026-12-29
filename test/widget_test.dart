import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'package:project11/data/app_state.dart';
import 'package:project11/data/network.dart';
import 'package:project11/main.dart';
import 'package:project11/screens/shell.dart';

import 'fakes.dart';

/// Stands in for the native video player, which tests do not have.
class FakeVideo extends VideoPlayerPlatform with MockPlatformInterfaceMixin {
  final calls = <String>[];
  final sources = <String>[];

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    sources.add(options.dataSource.uri!);
    return sources.length;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => Stream.value(VideoEvent(
        eventType: VideoEventType.initialized,
        duration: const Duration(seconds: 50),
        size: const Size(854, 480),
      ));

  @override
  Future<void> play(int playerId) async => calls.add('play');

  @override
  Future<void> pause(int playerId) async => calls.add('pause');

  @override
  Future<void> seekTo(int playerId, Duration position) async =>
      calls.add('seek ${position.inSeconds}');

  @override
  Future<Duration> getPosition(int playerId) async => const Duration(seconds: 42);

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<void> dispose(int playerId) async => calls.add('dispose');

  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const SizedBox.expand();
}

/// Animations loop forever, so advance time instead of pumpAndSettle.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder.hitTestable().first);
  await settle(tester);
}

/// Password and PIN hashing runs in a real isolate, outside the fake clock.
Future<void> hashing(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1500)));
  await settle(tester);
}

Future<void> show(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await settle(tester);
}

Future<void> enterPin(WidgetTester tester, String pin) async {
  await tester.enterText(find.byType(TextField).last, pin);
  await settle(tester);
  await tap(tester, find.text('Continue'));
}

void main() {
  for (final (size, scale) in const [
    (Size(320, 640), 1.3),
    (Size(360, 690), 1.0),
    (Size(430, 932), 1.3),
  ]) {
    testWidgets('every option works at $size, text x$scale', (tester) async {
      final video = VideoPlayerPlatform.instance = FakeVideo();
      final notifier = FakeNotifier();
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);

      final state = AppState(
        offlineRoot: 'unused',
        notifier: notifier,
        network: FakeNetwork(Connection.none),
      );
      await tester.pumpWidget(LumoraApp(state: state));
      await tester.pump(const Duration(seconds: 3));
      await settle(tester);
      await tap(tester, find.text('Next'));
      await tap(tester, find.text('Next'));
      await tap(tester, find.text('Get Started'));

      // Account: validation, sign up, sign out, wrong password, sign in.
      await show(tester, find.text('Sign In'));
      await tap(tester, find.text('Sign In'));
      expect(find.text('Enter a valid email'), findsOneWidget);
      await show(tester, find.text('New here? Create account'));
      await tap(tester, find.text('New here? Create account'));
      Finder field(String label) => find.widgetWithText(TextFormField, label);
      await tester.enterText(field('Name'), 'Asha');
      await tester.enterText(field('Email'), 'asha@mail.test');
      await tester.enterText(field('Password'), 'secret1');
      await show(tester, find.text('Sign Up'));
      await tap(tester, find.text('Sign Up'));
      await hashing(tester);
      expect(find.text('Hello, Asha'), findsOneWidget);
      expect(find.text('Continue watching'), findsNothing);

      // Scroll the whole home page, including the cinematic section.
      for (var i = 0; i < 30; i++) {
        await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -250));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await settle(tester);
      expect(find.text('Explore the library'), findsOneWidget);

      // Search, then every action on the detail page.
      await tap(tester, find.byIcon(Icons.search_rounded));
      await tester.enterText(find.byType(TextField), 'ember');
      await settle(tester);
      await tap(tester, find.text('EMBER PEAKS'));
      await show(tester, find.text('Remind me'));
      await tap(tester, find.text('Watchlist'));
      expect(state.watchlist, {'ember'});
      await tap(tester, find.text('Download'));
      expect(find.text('Waiting'), findsOneWidget);
      await tap(tester, find.text('Waiting'));
      await tap(tester, find.text('Stop'));
      expect(state.downloads, isEmpty);
      await tap(tester, find.text('Download'));
      await tap(tester, find.text('Remind me'));
      await tap(tester, find.text('Tomorrow at 8 PM'));
      expect(notifier.planned.values.any((p) => p.movie == 'ember' && p.at.hour == 20), isTrue);
      await tap(tester, find.text('Reminder on'));
      await tap(tester, find.text('Turn off reminder'));
      expect(state.reminders, isEmpty);

      // Player: plays, changes stream with the quality, locks Full HD.
      await show(tester, find.text('Play'));
      await tap(tester, find.text('Play'));
      expect(video.sources.last, contains('720p'));
      await tap(tester, find.text('Auto (720p)'));
      await tap(tester, find.text('SD 480p'));
      expect(video.sources.last, contains('480p'));

      // On its side the video must use the full width of the phone.
      tester.view.physicalSize = size.flipped;
      await settle(tester);
      expect(tester.getSize(find.byType(Scaffold).hitTestable().last).width, size.height);
      tester.view.physicalSize = size;
      await settle(tester);
      // The controls have hidden themselves by now: a tap brings them back.
      await tester.tapAt(Offset(size.width / 2, size.height * .2));
      await settle(tester);

      await tap(tester, find.text('480p'));
      await tap(tester, find.text('Full HD 1080p'));
      expect(find.text('Choose your plan'), findsOneWidget);
      await show(tester, find.text('Switch to Premium'));
      await tap(tester, find.text('Switch to Premium'));
      expect(state.plan, Plan.premium);
      await tap(tester, find.text('480p'));
      await tap(tester, find.text('Full HD 1080p'));
      expect(video.sources.last, contains('1080p'));
      await tap(tester, find.byType(BackButton));
      expect(state.history['ember'], closeTo(.84, .01));
      await tap(tester, find.byType(BackButton));

      await tap(tester, find.byIcon(Icons.bookmark_rounded));
      expect(find.text('Ember Peaks'), findsOneWidget);
      await tap(tester, find.text('Downloads'));
      expect(find.text('Waiting for network'), findsOneWidget);
      await tap(tester, find.byTooltip('Remove'));
      await tap(tester, find.widgetWithText(FilledButton, 'Remove'));
      expect(find.text('No downloads yet'), findsOneWidget);

      // Profile: theme, kids mode with its PIN, sign out.
      await tap(tester, find.byIcon(Icons.person_rounded));
      Brightness theme() => Theme.of(tester.element(find.byType(Shell))).brightness;
      expect(theme(), Brightness.light);
      await show(tester, find.text('Black theme'));
      await tap(tester, find.text('Black theme'));
      expect(theme(), Brightness.dark);
      await tester.scrollUntilVisible(find.text('Kids mode'), 150,
          scrollable: find.byType(Scrollable).last);
      await tester.drag(find.byType(ListView).last, const Offset(0, -300));
      await settle(tester);
      await show(tester, find.text('Kids mode'));
      await tap(tester, find.text('Kids mode'));
      await enterPin(tester, '1111');
      await enterPin(tester, '2222');
      expect(find.text('The PINs did not match'), findsOneWidget);
      await enterPin(tester, '4321');
      await enterPin(tester, '4321');
      await hashing(tester);
      expect(state.kidsMode, isTrue);
      await show(tester, find.text('Sign out'));
      await tap(tester, find.text('Sign out'));
      await enterPin(tester, '1234');
      await hashing(tester);
      expect(find.text('Wrong PIN'), findsOneWidget);
      await tap(tester, find.text('Cancel'));
      await show(tester, find.text('Kids mode'));
      await tap(tester, find.text('Kids mode'));
      await enterPin(tester, '4321');
      await hashing(tester);
      expect(state.kidsMode, isFalse);
      await show(tester, find.text('Sign out'));
      await tap(tester, find.text('Sign out'));
      await hashing(tester);
      expect(find.text('Welcome back'), findsOneWidget);
      expect(notifier.planned, isEmpty);

      await tester.enterText(field('Email'), 'asha@mail.test');
      await tester.enterText(field('Password'), 'wrong-one');
      await show(tester, find.text('Sign In'));
      await tap(tester, find.text('Sign In'));
      await hashing(tester);
      expect(find.text('Wrong email or password.'), findsOneWidget);
      await tester.enterText(field('Password'), 'secret1');
      await show(tester, find.text('Sign In'));
      await tap(tester, find.text('Sign In'));
      await hashing(tester);
      expect(find.text('Hello, Asha'), findsOneWidget);

      // The bell counts new items until they have been seen.
      expect(state.unread, greaterThan(0));
      await tap(tester, find.byTooltip('Notifications'));
      expect(state.unread, 0);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
