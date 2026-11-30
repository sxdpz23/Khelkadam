import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class HomeVideo extends StatefulWidget {
  const HomeVideo({super.key, required this.soundEnabled, required this.faded});

  final bool soundEnabled;
  final bool faded;

  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  State<HomeVideo> createState() => _HomeVideoState();
}

class _HomeVideoState extends State<HomeVideo> {
  final _player = VideoPlayerController.asset('assets/video/home_loop.mp4');
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      await _player.initialize();
      if (!mounted) return;
      await _player.setLooping(true);
      if (!mounted) return;
      await _player.setVolume(widget.soundEnabled ? 0.35 : 0);
      if (!mounted) return;
      await _player.play();
      if (mounted) setState(() => _ready = true);
    } catch (error) {
      debugPrint('Home background video unavailable: $error');
    }
  }

  @override
  void didUpdateWidget(HomeVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_player.value.isInitialized &&
        oldWidget.soundEnabled != widget.soundEnabled) {
      unawaited(_player.setVolume(widget.soundEnabled ? 0.35 : 0));
    }
  }

  @override
  void dispose() {
    unawaited(_player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: AnimatedOpacity(
        opacity: _ready ? 1 : 0,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        child: _ready
            ? Stack(
                fit: StackFit.expand,
                children: [
                  ClipRect(
                    child: FittedBox(
                      fit: BoxFit.cover,
                      child: SizedBox.fromSize(
                        size: _player.value.size,
                        child: VideoPlayer(_player),
                      ),
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeInOutCubic,
                    color: widget.faded
                        ? const Color(0xccffffff)
                        : const Color(0x38fffaf0),
                  ),
                ],
              )
            : const SizedBox.expand(),
      ),
    ),
  );
}
