import 'dart:async';
import 'dart:io';

import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import '../models/recording.dart';
import '../theme/app_theme.dart';
import 'record_audio_screen.dart';

/// Audio playback screen powered by `just_audio`.
class AudioPlayerScreen extends StatefulWidget {
  const AudioPlayerScreen({
    super.key,
    required this.recording,
  });

  final Recording recording;

  @override
  State<AudioPlayerScreen> createState() => _AudioPlayerScreenState();
}

class _AudioPlayerScreenState extends State<AudioPlayerScreen> {
  static const List<double> _speedOptions = [0.5, 1.0, 1.25, 1.5, 2.0];

  final AudioPlayer _player = AudioPlayer();
  bool _isInitializing = true;
  String? _errorMessage;
  double _playbackSpeed = 1.0;

  @override
  void initState() {
    super.initState();
    unawaited(_initPlayer());
  }

  Future<void> _initPlayer() async {
    final file = File(widget.recording.filePath);
    if (!file.existsSync()) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _errorMessage = 'Audio file could not be found on this device.';
      });
      return;
    }

    try {
      await _player.setFilePath(file.path);
      await _player.setSpeed(_playbackSpeed);
      if (!mounted) return;
      setState(() => _isInitializing = false);
      await _player.play();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _errorMessage = 'Unable to play audio: $e';
      });
    }
  }

  @override
  void dispose() {
    unawaited(_player.dispose());
    super.dispose();
  }

  String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> _cycleSpeed() async {
    final idx = _speedOptions.indexOf(_playbackSpeed);
    final next = _speedOptions[(idx + 1) % _speedOptions.length];
    await _player.setSpeed(next);
    if (!mounted) return;
    setState(() => _playbackSpeed = next);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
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
          : _isInitializing
              ? const Center(
                  child: CircularProgressIndicator(color: AppTheme.accentOrange),
                )
              : Column(
                  children: [
                    Expanded(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 36,
                            ),
                            decoration: BoxDecoration(
                              color: RecordAudioScreen.navyBackground,
                              borderRadius: BorderRadius.circular(28),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.08),
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 84,
                                  height: 84,
                                  decoration: BoxDecoration(
                                    color: AppTheme.accentOrange
                                        .withValues(alpha: 0.16),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.graphic_eq_rounded,
                                    color: AppTheme.accentOrange,
                                    size: 44,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Text(
                                  widget.recording.scriptTitle,
                                  textAlign: TextAlign.center,
                                  style: textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Audio recording • ${widget.recording.formattedDuration}',
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: AppTheme.textSecondary,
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
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                        decoration: const BoxDecoration(
                          color: AppTheme.surfaceCard,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(24),
                          ),
                        ),
                        child: StreamBuilder<Duration>(
                          stream: _player.positionStream,
                          builder: (context, posSnap) {
                            final position = posSnap.data ?? Duration.zero;
                            final total = _player.duration ??
                                widget.recording.duration;
                            final maxMs = total.inMilliseconds
                                .toDouble()
                                .clamp(1.0, double.infinity);
                            final posMs = position.inMilliseconds
                                .toDouble()
                                .clamp(0.0, maxMs);

                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Slider(
                                  value: posMs,
                                  min: 0.0,
                                  max: maxMs,
                                  activeColor: AppTheme.accentOrange,
                                  inactiveColor:
                                      Colors.white.withValues(alpha: 0.16),
                                  onChanged: (ms) {
                                    _player.seek(
                                      Duration(milliseconds: ms.round()),
                                    );
                                  },
                                ),
                                Row(
                                  children: [
                                    StreamBuilder<PlayerState>(
                                      stream: _player.playerStateStream,
                                      builder: (context, stateSnap) {
                                        final state = stateSnap.data;
                                        final playing = (state?.playing ?? false) &&
                                            state?.processingState !=
                                                ProcessingState.completed;
                                        return IconButton(
                                          onPressed: () async {
                                            if (playing) {
                                              await _player.pause();
                                            } else {
                                              if (state?.processingState ==
                                                  ProcessingState.completed) {
                                                await _player.seek(Duration.zero);
                                              }
                                              await _player.play();
                                            }
                                          },
                                          icon: Icon(
                                            playing
                                                ? Icons.pause_rounded
                                                : Icons.play_arrow_rounded,
                                            color: AppTheme.accentOrange,
                                            size: 32,
                                          ),
                                        );
                                      },
                                    ),
                                    Text(
                                      '${_formatDuration(position)} / ${_formatDuration(total)}',
                                      style: textTheme.labelMedium?.copyWith(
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
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}
