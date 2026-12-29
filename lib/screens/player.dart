import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../core/theme.dart';
import '../data/app_state.dart';
import '../data/movie.dart';
import '../widgets/effects.dart';
import '../widgets/poster.dart';
import '../widgets/quality_sheet.dart';

/// Plays the downloaded file when there is one, otherwise streams the clip.
class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, required this.movie});

  final Movie movie;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late AppState state;
  VideoPlayerController? video;
  Timer? hider;
  double volume = .8;
  bool controls = true, failed = false, wasPlaying = false, fromFile = false;
  int height = 0;

  bool get ready => video?.value.isInitialized ?? false;
  bool get loading => !failed && (!ready || video!.value.isBuffering);
  bool get playing => video?.value.isPlaying ?? false;
  double get position => (video?.value.position.inMilliseconds ?? 0) / 1000;
  double get total => (video?.value.duration.inMilliseconds ?? 0) / 1000;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([]); // follow the phone
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    state = AppScope.of(context);
    if (video == null) _load();
  }

  /// Plays from [at], or from where the user left off.
  Future<void> _load({Duration? at, bool play = true}) async {
    final saved = state.offline?.path(widget.movie.id);
    fromFile = saved != null;
    height = state.heightFor(widget.movie);
    final player = video = saved != null
        ? VideoPlayerController.file(File(saved))
        : VideoPlayerController.networkUrl(Uri.parse(widget.movie.streams[height]!));
    try {
      await player.initialize();
      // The screen may have closed, or a retry replaced this controller.
      if (!mounted || video != player) return;
      player.addListener(_onVideo);
      await player.setVolume(volume);
      final seen = state.history[widget.movie.id] ?? 0;
      final start = at ?? player.value.duration * (seen < .95 ? seen : 0);
      if (start > Duration.zero) await player.seekTo(start);
      if (play) await player.play();
      if (mounted) setState(() {});
    } catch (error) {
      debugPrint('Playback failed: $error');
      if (mounted && video == player) setState(() => failed = true);
    }
  }

  void _reload({Duration? at, bool play = true}) {
    video?.removeListener(_onVideo);
    video?.dispose();
    setState(() => failed = false);
    _load(at: at, play: play);
  }

  void _setQuality(Quality q) {
    state.update(() => state.quality = q);
    // Same picture size: nothing to reload.
    if (state.heightFor(widget.movie) == height) return;
    _reload(at: ready ? video!.value.position : null, play: playing || !ready);
  }

  void _onVideo() {
    if (!mounted) return;
    if (playing != wasPlaying) {
      wasPlaying = playing;
      if (playing) {
        _autoHide();
      } else {
        controls = true;
      }
    }
    setState(() {});
  }

  @override
  void dispose() {
    hider?.cancel();
    if (ready && total > 0) {
      final s = state, id = widget.movie.id, p = (position / total).clamp(0.0, 1.0);
      // Deferred: listeners cannot rebuild while the tree is being torn down.
      scheduleMicrotask(() => s.watch(id, p));
    }
    video?.removeListener(_onVideo);
    video?.dispose();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    super.dispose();
  }

  void _autoHide() {
    hider?.cancel();
    hider = Timer(const Duration(seconds: 4), () {
      if (mounted && playing) setState(() => controls = false);
    });
  }

  Future<void> _toggle() async {
    final player = video;
    if (player == null || !ready) return;
    if (playing) {
      await player.pause();
    } else {
      if (position >= total) await player.seekTo(Duration.zero);
      await player.play();
    }
  }

  void _seek(double seconds) {
    if (!ready) return;
    video!.seekTo(Duration(milliseconds: (seconds.clamp(0, total) * 1000).round()));
    _autoHide();
  }

  String _time(double s) => '${s ~/ 60}:${(s.toInt() % 60).toString().padLeft(2, '0')}';

  Widget _screen() {
    if (ready) {
      return Center(
        child: AspectRatio(
          aspectRatio: video!.value.aspectRatio,
          child: VideoPlayer(video!),
        ),
      );
    }
    return Center(
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Artwork(widget.movie, radius: 0),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Theme(
        data: buildTheme(Brightness.dark),
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle(Brightness.dark),
          child: Builder(builder: _player),
        ),
      );

  Widget _player(BuildContext context) {
    final m = widget.movie;
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          setState(() => controls = !controls);
          _autoHide();
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            _screen(),
            AnimatedOpacity(
              opacity: controls ? 1 : 0,
              duration: const Duration(milliseconds: 300),
              child: IgnorePointer(
                ignoring: !controls,
                child: ColoredBox(
                  color: Colors.black45,
                  child: SafeArea(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const BackButton(),
                            Expanded(
                              child: Text(m.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 18, fontWeight: FontWeight.w800)),
                            ),
                            if (fromFile)
                              const Padding(
                                padding: EdgeInsets.only(right: 16),
                                child: Text('Downloaded'),
                              )
                            else
                              TextButton.icon(
                                onPressed: () => showQualitySheet(
                                  context,
                                  heights: m.streams.keys,
                                  onUpgrade: () => video?.pause(),
                                  onPicked: _setQuality,
                                ),
                                icon: const Icon(Icons.hd_outlined),
                                label: Text(state.quality == Quality.auto
                                    ? 'Auto (${height}p)'
                                    : '${height}p'),
                              ),
                          ],
                        ),
                        const Spacer(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              tooltip: 'Back 10 seconds',
                              iconSize: 40,
                              onPressed: () => _seek(position - 10),
                              icon: const Icon(Icons.replay_10_rounded),
                            ),
                            const SizedBox(width: 24),
                            Pressable(
                              onTap: _toggle,
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: const BoxDecoration(
                                    shape: BoxShape.circle, gradient: AppColors.gradient),
                                child: loading
                                    ? const SizedBox.square(
                                        dimension: 40,
                                        child: Padding(
                                          padding: EdgeInsets.all(5),
                                          child: CircularProgressIndicator(
                                              color: Colors.white, strokeWidth: 3),
                                        ),
                                      )
                                    : Icon(
                                        playing
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        size: 40,
                                        color: Colors.white,
                                        semanticLabel: playing ? 'Pause' : 'Play',
                                      ),
                              ),
                            ),
                            const SizedBox(width: 24),
                            IconButton(
                              tooltip: 'Forward 10 seconds',
                              iconSize: 40,
                              onPressed: () => _seek(position + 10),
                              icon: const Icon(Icons.forward_10_rounded),
                            ),
                          ],
                        ),
                        const Spacer(),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            children: [
                              Text(_time(position)),
                              Expanded(
                                child: Slider(
                                  value: position.clamp(0, math.max(total, 1)),
                                  max: math.max(total, 1),
                                  onChanged: _seek,
                                ),
                              ),
                              Text(_time(total)),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            children: [
                              const Icon(Icons.volume_up_rounded),
                              Expanded(
                                child: Slider(
                                  value: volume,
                                  onChanged: (v) {
                                    setState(() => volume = v);
                                    video?.setVolume(v);
                                  },
                                ),
                              ),
                              IconButton(
                                tooltip: 'Rotate',
                                onPressed: () => SystemChrome.setPreferredOrientations(
                                  MediaQuery.orientationOf(context) == Orientation.portrait
                                      ? [DeviceOrientation.landscapeLeft]
                                      : [DeviceOrientation.portraitUp],
                                ),
                                icon: const Icon(Icons.screen_rotation_rounded),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          'Clip: ${m.clipName} © Blender Foundation, CC BY',
                          style: const TextStyle(fontSize: 11, color: Colors.white54),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Above the controls so that Retry is always reachable.
            if (failed)
              Align(
                alignment: const Alignment(0, .4),
                child: FilledButton.icon(
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Could not play. Retry'),
                ),
              )
            else if (loading && !controls)
              const IgnorePointer(child: Center(child: CircularProgressIndicator())),
          ],
        ),
      ),
    );
  }
}
