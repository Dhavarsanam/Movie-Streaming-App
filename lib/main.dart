import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'core/theme.dart';
import 'data/accounts.dart';
import 'data/app_state.dart';
import 'data/local_db.dart';
import 'data/network.dart';
import 'data/notifier.dart';
import 'screens/onboarding.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Only the player turns sideways; it lifts this while it is open.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(LumoraApp(state: await _loadState()));
}

/// The database, downloads and notifications run on Android, iOS and macOS.
/// The web and Windows previews keep everything in memory.
Future<AppState> _loadState() async {
  const supported = {TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.macOS};
  if (kIsWeb || !supported.contains(defaultTargetPlatform)) {
    return AppState(network: kIsWeb ? Network() : null);
  }
  try {
    final notifier = Notifier();
    await notifier.init();
    return AppState(
      accounts: await Accounts.open(),
      openDb: LocalDb.open,
      offlineRoot: '${(await getApplicationDocumentsDirectory()).path}/downloads',
      notifier: notifier,
      network: Network(),
    );
  } catch (error, stack) {
    FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack));
    return AppState();
  }
}

class LumoraApp extends StatefulWidget {
  const LumoraApp({super.key, this.state});

  final AppState? state;

  @override
  State<LumoraApp> createState() => _LumoraAppState();
}

class _LumoraAppState extends State<LumoraApp> {
  late final state = widget.state ?? AppState();
  final messenger = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    state.onDownloadFailed = (title) => messenger.currentState?.showSnackBar(
          SnackBar(content: Text('Could not download $title. Check your connection.')),
        );
  }

  @override
  void dispose() {
    state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: ValueListenableBuilder(
        valueListenable: state.darkMode,
        builder: (_, dark, _) => MaterialApp(
          title: 'Lumora',
          scaffoldMessengerKey: messenger,
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          scrollBehavior: const _AnyDragScroll(),
          // Keeps a phone-shaped layout on big screens. A phone on its side is
          // wide too, but its short side gives it away.
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: overlayStyle(Theme.of(context).brightness),
            child: ColoredBox(
              color: context.isDark ? const Color(0xFF16161A) : const Color(0xFFE9E9EF),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).shortestSide < 500
                        ? double.infinity
                        : 480,
                  ),
                  // Large text is respected up to the size the layouts allow.
                  child: ClipRect(
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.3,
                      child: child!,
                    ),
                  ),
                ),
              ),
            ),
          ),
          home: const SplashScreen(),
        ),
      ),
    );
  }
}

class _AnyDragScroll extends MaterialScrollBehavior {
  const _AnyDragScroll();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();
}
