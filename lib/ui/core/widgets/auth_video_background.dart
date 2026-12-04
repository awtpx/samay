import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import '../state/app_controller.dart';

/// Full-bleed looping muted motion-graphics gradient background for auth screens.
class AuthVideoBackground extends StatefulWidget {
  const AuthVideoBackground({
    super.key,
    this.assetPath = 'assets/videos/videoback.mp4',
  });

  final String assetPath;

  @override
  State<AuthVideoBackground> createState() => _AuthVideoBackgroundState();
}

class _AuthVideoBackgroundState extends State<AuthVideoBackground>
    with WidgetsBindingObserver {
  VideoPlayerController? _controller;
  bool _ready = false;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initVideo();
  }

  Future<void> _initVideo() async {
    VideoPlayerController? controller;
    try {
      controller = VideoPlayerController.asset(
        widget.assetPath,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      await controller.initialize();
      if (_disposed || !mounted) {
        try {
          await controller.dispose();
        } catch (_) {}
        return;
      }
      _controller = controller;
      // Browser autoplay requires muted playback before play().
      await controller.setVolume(0);
      await controller.setLooping(true);
      await controller.play();
      if (!_disposed && mounted) {
        setState(() => _ready = true);
      }
    } catch (_) {
      // Graceful fallback to static canvas when platform video is unavailable.
      try {
        await controller?.dispose();
      } catch (_) {}
      _controller = null;
      if (!_disposed && mounted) {
        setState(() => _ready = false);
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _controller;
    if (c == null || !_ready) return;
    if (state == AppLifecycleState.resumed) {
      c.play();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      c.pause();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    try {
      _controller?.dispose();
    } catch (_) {}
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.watch<AppController>().tokens;
    final c = _controller;
    final hasVideo =
        _ready &&
        c != null &&
        c.value.isInitialized &&
        c.value.size.width > 0 &&
        c.value.size.height > 0;

    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: tokens.canvas),
            AnimatedOpacity(
              opacity: hasVideo ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 450),
              child: hasVideo
                  ? SizedBox.expand(
                      child: FittedBox(
                        fit: BoxFit.cover,
                        clipBehavior: Clip.hardEdge,
                        child: SizedBox(
                          width: c.value.size.width,
                          height: c.value.size.height,
                          child: VideoPlayer(c),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            // Soft translucent scrim preserves readability over animated gradients.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    tokens.canvas.withValues(alpha: 0.74),
                    tokens.canvas.withValues(alpha: 0.28),
                    tokens.canvas.withValues(alpha: 0.42),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
