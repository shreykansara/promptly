import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../models/recording.dart';
import '../theme/app_theme.dart';

/// Custom video playback screen powered by `video_player`.
class VideoPlayerScreen extends StatefulWidget {
  const VideoPlayerScreen({
    super.key,
    required this.recording,
  });

  final Recording recording;

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  static const List<double> _speedOptions = [0.5, 1.0, 1.25, 1.5, 2.0];

  VideoPlayerController? _controller;
  bool _isInitializing = true;
  String? _errorMessage;
  double _playbackSpeed = 1.0;

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  Future<void> _initPlayer() async {
    final file = File(widget.recording.filePath);
    if (!file.existsSync()) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _errorMessage = 'Video file could not be found on this device.';
      });
      return;
    }

    final controller = VideoPlayerController.file(file);
    _controller = controller;
    controller.addListener(_onPlayerUpdate);
    try {
      await controller.initialize();
      await controller.setPlaybackSpeed(_playbackSpeed);
      if (!mounted) return;
      setState(() => _isInitializing = false);
      await controller.play();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _errorMessage = 'Unable to play video: $e';
      });
    }
  }

  void _onPlayerUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    final controller = _controller;
    controller?.removeListener(_onPlayerUpdate);
    controller?.dispose();
    super.dispose();
  }

  String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> _togglePlayPause() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      if (controller.value.position >= controller.value.duration) {
        await controller.seekTo(Duration.zero);
      }
      await controller.play();
    }
  }

  Future<void> _cycleSpeed() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final idx = _speedOptions.indexOf(_playbackSpeed);
    final next = _speedOptions[(idx + 1) % _speedOptions.length];
    await controller.setPlaybackSpeed(next);
    if (!mounted) return;
    setState(() => _playbackSpeed = next);
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text(
          widget.recording.scriptTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: _errorMessage != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppTheme.textSecondary),
                ),
              ),
            )
          : _isInitializing ||
                  controller == null ||
                  !controller.value.isInitialized
              ? const Center(
                  child: CircularProgressIndicator(color: AppTheme.accentOrange),
                )
              : Column(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: _togglePlayPause,
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: controller.value.aspectRatio > 0
                                ? controller.value.aspectRatio
                                : 9 / 16,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                VideoPlayer(controller),
                                if (!controller.value.isPlaying)
                                  Container(
                                    width: 68,
                                    height: 68,
                                    decoration: BoxDecoration(
                                      color: AppTheme.background
                                          .withValues(alpha: 0.72),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.play_arrow_rounded,
                                      color: Colors.white,
                                      size: 38,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    SafeArea(
                      top: false,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                        decoration: const BoxDecoration(
                          color: AppTheme.surfaceCard,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(24),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Slider(
                              value: controller.value.position.inMilliseconds
                                  .toDouble()
                                  .clamp(
                                    0.0,
                                    controller.value.duration.inMilliseconds
                                        .toDouble()
                                        .clamp(1.0, double.infinity),
                                  ),
                              min: 0.0,
                              max: controller.value.duration.inMilliseconds
                                  .toDouble()
                                  .clamp(1.0, double.infinity),
                              activeColor: AppTheme.accentOrange,
                              inactiveColor:
                                  Colors.white.withValues(alpha: 0.16),
                              onChanged: (ms) {
                                controller.seekTo(
                                  Duration(milliseconds: ms.round()),
                                );
                              },
                            ),
                            Row(
                              children: [
                                IconButton(
                                  onPressed: _togglePlayPause,
                                  icon: Icon(
                                    controller.value.isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    color: AppTheme.accentOrange,
                                    size: 30,
                                  ),
                                ),
                                Text(
                                  '${_formatDuration(controller.value.position)} / ${_formatDuration(controller.value.duration)}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(
                                        color: AppTheme.textSecondary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                                const Spacer(),
                                ActionChip(
                                  label: Text(
                                    '${_playbackSpeed == _playbackSpeed.roundToDouble() ? _playbackSpeed.round() : _playbackSpeed}x',
                                    style: const TextStyle(
                                      color: AppTheme.accentOrange,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  backgroundColor: AppTheme.background,
                                  side: BorderSide(
                                    color: Colors.white.withValues(alpha: 0.1),
                                  ),
                                  onPressed: _cycleSpeed,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}
