import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'accounts.dart';
import 'local_db.dart';
import 'movie.dart';
import 'network.dart';
import 'notifier.dart';
import 'offline_store.dart';

enum Quality {
  auto('Auto', 0),
  sd('SD 480p', 480),
  hd('HD 720p', 720),
  fullHd('Full HD 1080p', 1080);

  const Quality(this.label, this.height);

  final String label;
  final int height;
}

/// What each plan unlocks. Every line here is enforced by the app.
enum Plan {
  free('Free', '₹0', 720, 2, 'Free titles • HD 720p • 2 downloads'),
  basic('Basic', '₹149', 720, 5, 'Every title • HD 720p • 5 downloads'),
  premium('Premium', '₹299', 1080, null, 'Every title • Full HD • Unlimited downloads');

  const Plan(this.label, this.price, this.maxHeight, this.maxDownloads, this.perks);

  final String label, price, perks;
  final int maxHeight;
  final int? maxDownloads;
}

/// An entry on the notifications screen.
typedef FeedItem = ({String key, String kind, Movie movie});

/// The current user's state. The optional parts are missing on platforms that
/// cannot support them, and the matching options are then hidden.
class AppState extends ChangeNotifier {
  AppState({Accounts? accounts, this.openDb, this.offlineRoot, this.notifier, this.network})
      : accounts = accounts ?? Accounts.inMemory() {
    darkMode.value = this.accounts.setting('darkMode') == 'true';
  }

  final Accounts accounts;
  final Future<LocalDb> Function(String name)? openDb;
  final String? offlineRoot;
  final Notifier? notifier;
  final Network? network;

  /// White theme by default. Kept separate so that only a theme change
  /// rebuilds MaterialApp.
  final darkMode = ValueNotifier(false);

  /// Called with the title of a download that could not be completed.
  void Function(String title)? onDownloadFailed;

  Account? account;
  LocalDb? _db;
  OfflineStore? offline;
  StreamSubscription<Connection>? _networkChanges;
  Connection connection = Connection.unmetered;

  final watchlist = <String>{};
  final downloads = <String, double>{};
  final history = <String, double>{};
  final reminders = <String, DateTime>{};
  final _seen = <String>{};
  final _jobs = <String, Object>{};
  Quality quality = Quality.auto;
  Plan plan = Plan.free;
  bool kidsMode = false, newReleases = true, picks = true, wifiOnly = true;
  String _pinSalt = '', _pinHash = '';
  bool _disposed = false;

  String get userName => account?.name ?? 'Guest';
  bool get canDownload => offlineRoot != null;
  bool get canRemind => notifier != null;
  bool get hasPin => _pinHash.isNotEmpty;

  // ---------- session ----------

  /// Reopens the last session. False when nobody is signed in.
  Future<bool> resume() async {
    final session = accounts.setting('session') ?? '';
    final saved = accounts.byId(int.tryParse(session));
    if (session != 'guest' && saved == null) return false;
    await enter(saved);
    return true;
  }

  /// Opens [user]'s own data, or the guest profile when null.
  Future<void> enter(Account? user) async {
    await _closeProfile();
    account = user;
    final name = user == null ? 'guest' : 'user${user.id}';
    if (offlineRoot != null) offline = OfflineStore('$offlineRoot/$name');
    _db = await openDb?.call(name);
    final saved = await _db?.load();
    if (saved != null) _apply(saved);
    await accounts.setSetting('session', user == null ? 'guest' : '${user.id}');

    connection = await network?.current() ?? Connection.unmetered;
    _networkChanges = network?.changes.listen((c) {
      connection = c;
      _updateDownloads();
      notifyListeners();
    });
    _dropMissingFiles();
    _updateDownloads();
    notifyListeners();
    unawaited(_syncNotifications());
  }

  Future<void> leave() async {
    await _closeProfile();
    await accounts.setSetting('session', '');
    await notifier?.cancelAll();
    notifyListeners();
  }

  Future<void> _closeProfile() async {
    await _networkChanges?.cancel();
    _networkChanges = null;
    _jobs.clear(); // makes running downloads stale
    final db = _db;
    _db = null;
    await db?.close();
    account = null;
    offline = null;
    watchlist.clear();
    downloads.clear();
    history.clear();
    reminders.clear();
    _seen.clear();
    quality = Quality.auto;
    plan = Plan.free;
    kidsMode = false;
    newReleases = picks = wifiOnly = true;
    _pinSalt = _pinHash = '';
  }

  void _apply(SavedData saved) {
    final s = saved.settings;
    bool flag(String key, bool fallback) => s[key] == null ? fallback : s[key] == 'true';
    kidsMode = flag('kidsMode', kidsMode);
    newReleases = flag('newReleases', newReleases);
    picks = flag('picks', picks);
    wifiOnly = flag('wifiOnly', wifiOnly);
    quality = Quality.values.asNameMap()[s['quality']] ?? quality;
    plan = Plan.values.asNameMap()[s['plan']] ?? plan;
    _pinSalt = s['pinSalt'] ?? '';
    _pinHash = s['pinHash'] ?? '';
    _seen.addAll((s['seen'] ?? '').split(',').where((k) => k.isNotEmpty));
    watchlist.addAll(saved.watchlist);
    history.addAll(saved.history);
    downloads.addAll(saved.downloads);
    final now = DateTime.now();
    saved.reminders.forEach((id, at) {
      if (at.isAfter(now)) {
        reminders[id] = at;
      } else {
        _db?.remove('reminders', id);
      }
    });
  }

  /// Changes settings, saves them, and brings running downloads in line.
  void update(VoidCallback change) {
    change();
    _db?.saveSettings({
      'kidsMode': '$kidsMode',
      'newReleases': '$newReleases',
      'picks': '$picks',
      'wifiOnly': '$wifiOnly',
      'quality': quality.name,
      'plan': plan.name,
      'pinSalt': _pinSalt,
      'pinHash': _pinHash,
      'seen': _seen.join(','),
    });
    _updateDownloads();
    notifyListeners();
  }

  void setDarkMode(bool value) {
    darkMode.value = value;
    accounts.setSetting('darkMode', '$value');
  }

  // ---------- parental control ----------

  Future<void> setPin(String pin) async {
    final salt = newSalt();
    final hash = await hashSecret(pin, salt);
    update(() {
      _pinSalt = salt;
      _pinHash = hash;
    });
  }

  Future<bool> checkPin(String pin) async => await hashSecret(pin, _pinSalt) == _pinHash;

  void setKidsMode(bool on) {
    update(() => kidsMode = on);
    unawaited(_syncNotifications());
  }

  // ---------- catalog ----------

  /// Catalog after the parental filter.
  List<Movie> get visible => catalog.where((m) => !kidsMode || m.age <= 7).toList();

  List<Movie> byIds(Iterable<String> ids) {
    final shown = {for (final m in visible) m.id: m};
    return [for (final id in ids) ?shown[id]];
  }

  bool finished(String id) => (history[id] ?? 0) >= .95;

  /// Started but not finished, most recent first.
  List<Movie> get continueWatching =>
      byIds(history.keys.toList().reversed.where((id) => !finished(id)));

  /// Ranks unwatched titles by how often their genres appear in history.
  List<Movie> get recommended {
    final taste = <String, int>{};
    for (final m in catalog.where((m) => history.containsKey(m.id))) {
      for (final g in m.genres) {
        taste[g] = (taste[g] ?? 0) + 1;
      }
    }
    double score(Movie m) =>
        m.genres.fold<double>(0, (s, g) => s + (taste[g] ?? 0) * 10) + m.rating;
    return visible.where((m) => !history.containsKey(m.id)).toList()
      ..sort((a, b) => score(b).compareTo(score(a)));
  }

  /// Titles from the newest year in the catalog.
  List<Movie> get releases {
    final newest = catalog.map((m) => m.year).reduce(math.max);
    return visible.where((m) => m.year == newest).toList();
  }

  bool locked(Movie m) => m.premium && plan == Plan.free;

  void toggleWatchlist(String id) {
    if (watchlist.remove(id)) {
      _db?.remove('watchlist', id);
    } else {
      watchlist.add(id);
      _db?.save('watchlist', {'movie_id': id});
    }
    notifyListeners();
  }

  void watch(String id, double progress) {
    if (_disposed) return;
    history.remove(id); // re-inserting moves it to the most recent place
    history[id] = progress;
    _db?.save('history', {'movie_id': id, 'progress': progress});
    notifyListeners();
  }

  // ---------- quality ----------

  /// The stream height for [movie] with the current choice, connection and plan.
  int heightFor(Movie movie) {
    final wanted = quality != Quality.auto
        ? quality.height
        : connection == Connection.mobile
            ? 480
            : 720;
    final cap = math.min(wanted, plan.maxHeight);
    final heights = movie.streams.keys.toList()..sort();
    return heights.lastWhere((h) => h <= cap, orElse: () => heights.first);
  }

  // ---------- downloads ----------

  bool get _mayDownload =>
      connection == Connection.unmetered || (connection == Connection.mobile && !wifiOnly);

  bool isWaiting(String id) => (downloads[id] ?? 1) < 1 && !_jobs.containsKey(id);

  String get waitingLabel =>
      connection == Connection.none ? 'Waiting for network' : 'Waiting for Wi-Fi';

  bool get downloadsFull =>
      plan.maxDownloads != null && downloads.length >= plan.maxDownloads!;

  void startDownload(String id) {
    if (offline == null || downloads.containsKey(id) || downloadsFull) return;
    downloads[id] = 0;
    _db?.save('downloads', {'movie_id': id, 'progress': 0.0});
    _updateDownloads();
    notifyListeners();
  }

  /// Starts what may run now and pauses what may not.
  void _updateDownloads() {
    final store = offline;
    if (store == null) return;
    for (final id in downloads.keys.toList()) {
      if (downloads[id]! >= 1) continue;
      if (!_mayDownload) {
        if (_jobs.remove(id) != null) downloads[id] = 0;
      } else if (!_jobs.containsKey(id)) {
        _fetch(store, id);
      }
    }
  }

  /// A finished download whose file is gone cannot be played offline.
  void _dropMissingFiles() {
    final store = offline;
    if (store == null) return;
    [
      for (final e in downloads.entries)
        if (e.value >= 1 && store.path(e.key) == null) e.key,
    ].forEach(removeDownload);
  }

  Future<void> _fetch(OfflineStore store, String id) async {
    final movie = catalog.firstWhere((m) => m.id == id);
    // A pause, a removal or signing out makes this job stale.
    final job = _jobs[id] = Object();
    bool stale() => _disposed || _jobs[id] != job;
    try {
      final done = await store.download(
        id,
        Uri.parse(movie.streams[heightFor(movie)]!),
        cancelled: stale,
        onProgress: (p) {
          // 1 is reserved for a file that is safely on disk.
          if (stale() || p - (downloads[id] ?? 0) < .01) return;
          downloads[id] = p.clamp(0, .99);
          notifyListeners();
        },
      );
      if (!done || stale()) return;
      _jobs.remove(id);
      downloads[id] = 1;
      _db?.save('downloads', {'movie_id': id, 'progress': 1.0});
      notifyListeners();
    } catch (error) {
      if (stale()) return;
      debugPrint('Download of $id failed: $error');
      connection = await network?.current() ?? connection;
      if (stale()) return;
      if (!_mayDownload) {
        // The connection dropped: keep it queued for when it returns.
        _updateDownloads();
        notifyListeners();
        return;
      }
      removeDownload(id);
      onDownloadFailed?.call(movie.title);
    }
  }

  void removeDownload(String id) {
    _jobs.remove(id);
    downloads.remove(id);
    _db?.remove('downloads', id);
    offline?.delete(id);
    notifyListeners();
  }

  // ---------- notifications ----------

  List<FeedItem> get feed => [
        if (newReleases)
          for (final m in releases) (key: 'new-${m.id}', kind: 'New release', movie: m),
        if (picks)
          // Nothing is announced twice.
          for (final m
              in recommended.where((m) => !newReleases || !releases.contains(m)).take(2))
            (key: 'pick-${m.id}', kind: 'Picked for you', movie: m),
      ];

  int get unread => feed.where((f) => !_seen.contains(f.key)).length;

  void markFeedSeen() {
    if (unread > 0) update(() => _seen.addAll(feed.map((f) => f.key)));
  }

  /// When the user will be reminded, or null once that time has passed.
  DateTime? reminderFor(String id) {
    final at = reminders[id];
    return at != null && at.isAfter(DateTime.now()) ? at : null;
  }

  int _reminderId(String id) => 1000 + catalog.indexWhere((m) => m.id == id);

  Future<void> _scheduleReminder(Movie m, DateTime at) async => notifier!.schedule(
      _reminderId(m.id), at, 'Time to watch ${m.title}', m.tagline, m.id,
      exact: await notifier!.canBeExact());

  /// False when notifications are blocked in system settings.
  Future<bool> remind(Movie movie, DateTime at) async {
    if (notifier == null || !await notifier!.askPermission()) return false;
    await _scheduleReminder(movie, at);
    reminders[movie.id] = at;
    _db?.save('reminders', {'movie_id': movie.id, 'at': at.millisecondsSinceEpoch});
    notifyListeners();
    return true;
  }

  void cancelReminder(String id) {
    notifier?.cancel(_reminderId(id));
    reminders.remove(id);
    _db?.remove('reminders', id);
    notifyListeners();
  }

  /// Flips the weekly notifications. False when the system blocks them.
  Future<bool> setAlerts({bool? newReleases, bool? picks}) async {
    final turningOn = (newReleases ?? false) || (picks ?? false);
    if (turningOn && notifier != null && !await notifier!.askPermission()) return false;
    update(() {
      this.newReleases = newReleases ?? this.newReleases;
      this.picks = picks ?? this.picks;
    });
    await _syncNotifications();
    return true;
  }

  /// Plans the next four weeks: a release every Friday and a pick every
  /// Sunday, at 7 PM. Runs again on every launch, so it never runs dry.
  Future<void> _syncNotifications() async {
    final n = notifier;
    if (n == null) return;
    final now = DateTime.now();

    Future<void> weekly(int id, bool on, int weekday, String title, List<Movie> from) async {
      for (var week = 0; week < 4; week++) {
        await n.cancel(id + week);
        if (!on || from.isEmpty) continue;
        var days = (weekday - now.weekday) % 7;
        if (days == 0 && now.hour >= 19) days = 7;
        final at = DateTime(now.year, now.month, now.day + days + week * 7, 19);
        final m = from[week % from.length];
        await n.schedule(id + week, at, title, '${m.title}: ${m.tagline}', m.id);
      }
    }

    try {
      final wanted = newReleases || picks || reminders.isNotEmpty;
      if (wanted && !await n.askPermission()) return;
      await weekly(100, newReleases, DateTime.friday, 'New on Lumora', releases);
      await weekly(200, picks, DateTime.sunday, 'Picked for you', recommended);
      // Signing out cancels everything, so put this user's reminders back.
      for (final m in byIds(reminders.keys)) {
        final at = reminderFor(m.id);
        if (at != null) await _scheduleReminder(m, at);
      }
    } catch (error) {
      debugPrint('Could not schedule notifications: $error');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _networkChanges?.cancel();
    darkMode.dispose();
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
