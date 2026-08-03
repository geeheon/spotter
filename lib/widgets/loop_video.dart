import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Muted, auto-playing, looping demo clip from the asset bundle — behaves
/// like an animated figure. Shows [thumb] (when given) until the first video
/// frame is ready, and falls back to the thumb permanently if the platform
/// can't play the clip (e.g. widget tests, where the plugin has no host).
class LoopVideo extends StatefulWidget {
  final String asset;
  final String? thumb;
  const LoopVideo({required this.asset, this.thumb, super.key});

  @override
  State<LoopVideo> createState() => _LoopVideoState();
}

class _LoopVideoState extends State<LoopVideo> {
  VideoPlayerController? _controller;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final c = VideoPlayerController.asset(widget.asset);
      _controller = c;
      await c.initialize();
      await c.setLooping(true);
      await c.setVolume(0);
      await c.play();
      if (mounted) setState(() => _ready = true);
    } catch (_) {
      // Keep showing the thumbnail.
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    if (_ready && c != null) {
      return Center(
        child: AspectRatio(
          aspectRatio: c.value.aspectRatio,
          child: VideoPlayer(c),
        ),
      );
    }
    if (widget.thumb != null) {
      return Center(
        child: Image.asset(widget.thumb!,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const SizedBox.shrink()),
      );
    }
    return const SizedBox.shrink();
  }
}
