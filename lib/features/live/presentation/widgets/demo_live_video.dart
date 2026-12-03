import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/widgets/profile_avatar.dart';

/// Short looping demo clip (≈2–3s) used instead of a still photo.
class DemoLiveVideo extends StatefulWidget {
  const DemoLiveVideo({
    super.key,
    required this.url,
    this.fallbackName = 'Live',
    this.fallbackUrl,
    this.muted = true,
    this.fit = BoxFit.cover,
    this.clipSeconds = 2.8,
  });

  /// Asset path (`assets/...`) or HTTPS URL.
  final String url;
  final String fallbackName;
  final String? fallbackUrl;
  final bool muted;
  final BoxFit fit;

  /// Only the first [clipSeconds] play, then restart — short live-feel clip.
  final double clipSeconds;

  @override
  State<DemoLiveVideo> createState() => _DemoLiveVideoState();
}

class _DemoLiveVideoState extends State<DemoLiveVideo> {
  VideoPlayerController? _controller;
  var _failed = false;
  var _seeking = false;

  Duration get _clip => Duration(
    milliseconds: (widget.clipSeconds * 1000).round().clamp(1500, 3500),
  );

  static bool _isAsset(String url) =>
      url.startsWith('assets/') || url.startsWith('asset:');

  static String _assetPath(String url) =>
      url.startsWith('asset:') ? url.substring('asset:'.length) : url;

  @override
  void initState() {
    super.initState();
    _open(widget.url);
  }

  @override
  void didUpdateWidget(covariant DemoLiveVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url ||
        oldWidget.clipSeconds != widget.clipSeconds) {
      _open(widget.url);
    } else if (oldWidget.muted != widget.muted) {
      _controller?.setVolume(widget.muted ? 0 : 1);
    }
  }

  Future<void> _open(String url) async {
    final previous = _controller;
    if (previous != null) {
      previous.removeListener(_onTick);
    }
    _controller = null;
    await previous?.dispose();
    if (!mounted) return;
    setState(() => _failed = false);
    final controller = _isAsset(url)
        ? VideoPlayerController.asset(_assetPath(url))
        : VideoPlayerController.networkUrl(Uri.parse(url));
    try {
      await controller.initialize();
      await controller.setLooping(false);
      await controller.setVolume(widget.muted ? 0 : 1);
      controller.addListener(_onTick);
      await controller.play();
      if (!mounted) {
        controller.removeListener(_onTick);
        await controller.dispose();
        return;
      }
      setState(() => _controller = controller);
    } catch (_) {
      await controller.dispose();
      if (mounted) setState(() => _failed = true);
    }
  }

  void _onTick() {
    final controller = _controller;
    if (controller == null || _seeking || !controller.value.isInitialized) {
      return;
    }
    final end = controller.value.duration < _clip
        ? controller.value.duration
        : _clip;
    if (end > Duration.zero && controller.value.position >= end) {
      _seeking = true;
      unawaited(() async {
        try {
          await controller.seekTo(Duration.zero);
          if (!controller.value.isPlaying) {
            await controller.play();
          }
        } finally {
          _seeking = false;
        }
      }());
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onTick);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_failed || controller == null || !controller.value.isInitialized) {
      return ProfilePhoto(
        name: widget.fallbackName,
        url: widget.fallbackUrl,
        borderRadius: BorderRadius.zero,
        initialsSize: 64,
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        FittedBox(
          fit: widget.fit,
          clipBehavior: Clip.hardEdge,
          child: SizedBox(
            width: controller.value.size.width,
            height: controller.value.size.height,
            child: VideoPlayer(controller),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0x33000000),
                Color(0x00000000),
                Color(0x66000000),
              ],
              stops: [0, 0.45, 1],
            ),
          ),
        ),
      ],
    );
  }
}
