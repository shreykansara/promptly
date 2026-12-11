import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/recording.dart';
import '../providers/recording_provider.dart';
import '../screens/audio_player_screen.dart';
import '../screens/record_audio_screen.dart';
import '../screens/record_video_screen.dart';
import '../screens/video_player_screen.dart';
import '../theme/app_theme.dart';
import '../widgets/record_options_sheet.dart';
import '../widgets/recording_card_actions.dart';
import '../widgets/script_picker_sheet.dart';

enum _LibraryFilter {
  all('All'),
  video('Video'),
  audio('Audio');

  const _LibraryFilter(this.label);

  final String label;
}

/// Library screen displaying recorded videos and audio takes in a 2-column grid.
class VideosScreen extends ConsumerStatefulWidget {
  const VideosScreen({super.key});

  @override
  ConsumerState<VideosScreen> createState() => _VideosScreenState();
}

class _VideosScreenState extends ConsumerState<VideosScreen> {
  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  _LibraryFilter _filter = _LibraryFilter.all;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(
      () => ref.read(recordingsProvider.notifier).syncFromDisk(),
    );
  }

  Future<void> _refreshLibrary() =>
      ref.read(recordingsProvider.notifier).syncFromDisk();

  String _formatDate(DateTime date) {
    final month = _months[date.month - 1];
    return '$month ${date.day}, ${date.year}';
  }

  Future<void> _recordFirstVideo() async {
    final chosenScript = await ScriptPickerSheet.show(
      context,
      option: RecordOption.video,
    );
    if (!mounted || chosenScript == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecordVideoScreen(script: chosenScript),
      ),
    );
  }

  void _openPlayer(Recording recording) {
    final destination = switch (recording.type) {
      RecordingType.video => VideoPlayerScreen(recording: recording),
      RecordingType.audio => AudioPlayerScreen(recording: recording),
    };
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => destination),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allRecordings = ref.watch(recordingsProvider);
    final filtered = switch (_filter) {
      _LibraryFilter.all => allRecordings,
      _LibraryFilter.video =>
        allRecordings.where((r) => r.type == RecordingType.video).toList(),
      _LibraryFilter.audio =>
        allRecordings.where((r) => r.type == RecordingType.audio).toList(),
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Videos')),
      body: allRecordings.isEmpty
          ? RefreshIndicator(
              color: AppTheme.accentOrange,
              onRefresh: _refreshLibrary,
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: _EmptyLibraryState(onRecordPressed: _recordFirstVideo),
                  ),
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                  child: Row(
                    children: [
                      for (var i = 0; i < _LibraryFilter.values.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        _FilterChip(
                          label: _LibraryFilter.values[i].label,
                          selected: _filter == _LibraryFilter.values[i],
                          onTap: () => setState(
                            () => _filter = _LibraryFilter.values[i],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    color: AppTheme.accentOrange,
                    onRefresh: _refreshLibrary,
                    child: filtered.isEmpty
                        ? LayoutBuilder(
                            builder: (context, constraints) =>
                                SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: constraints.maxHeight,
                                ),
                                child: Center(
                                  child: Text(
                                    _filter == _LibraryFilter.video
                                        ? 'No video recordings yet.'
                                        : 'No audio recordings yet.',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(color: AppTheme.textSecondary),
                                  ),
                                ),
                              ),
                            ),
                          )
                        : GridView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 14,
                              crossAxisSpacing: 14,
                              mainAxisExtent: 215,
                            ),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final recording = filtered[index];
                              return _RecordingGridCard(
                                recording: recording,
                                dateLabel: _formatDate(recording.createdAt),
                                onTap: () => _openPlayer(recording),
                                onLongPress: () => showRecordingActionsSheet(
                                  context,
                                  ref,
                                  recording,
                                ),
                                onMenuSelected: (action) =>
                                    handleRecordingCardAction(
                                  context,
                                  ref,
                                  recording,
                                  action,
                                ),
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

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppTheme.accentOrange.withValues(alpha: 0.2)
          : AppTheme.surfaceCard,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? AppTheme.accentOrange
                  : Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppTheme.accentOrange : AppTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _RecordingGridCard extends StatelessWidget {
  const _RecordingGridCard({
    required this.recording,
    required this.dateLabel,
    required this.onTap,
    required this.onLongPress,
    required this.onMenuSelected,
  });

  final Recording recording;
  final String dateLabel;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final ValueChanged<RecordingCardAction> onMenuSelected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final thumbPath = recording.thumbnailPath;
    final hasThumb = recording.type == RecordingType.video &&
        thumbPath != null &&
        File(thumbPath).existsSync();

    return Material(
      color: AppTheme.surfaceCard,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (recording.type == RecordingType.audio)
                      Container(
                        color: RecordAudioScreen.navyBackground,
                        child: const Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.mic_rounded,
                                color: AppTheme.accentOrange,
                                size: 28,
                              ),
                              SizedBox(width: 6),
                              Icon(
                                Icons.graphic_eq_rounded,
                                color: Colors.white70,
                                size: 30,
                              ),
                            ],
                          ),
                        ),
                      )
                    else if (hasThumb)
                      Image.file(
                        File(thumbPath),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          color: const Color(0xFF1F1916),
                          child: const Center(
                            child: Icon(
                              Icons.videocam_rounded,
                              color: AppTheme.textSecondary,
                              size: 34,
                            ),
                          ),
                        ),
                      )
                    else
                      Container(
                        color: const Color(0xFF1F1916),
                        child: const Center(
                          child: Icon(
                            Icons.videocam_rounded,
                            color: AppTheme.textSecondary,
                            size: 34,
                          ),
                        ),
                      ),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          recording.formattedDuration,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          shape: BoxShape.circle,
                        ),
                        child: PopupMenuButton<RecordingCardAction>(
                          icon: const Icon(
                            Icons.more_vert_rounded,
                            size: 18,
                            color: Colors.white,
                          ),
                          color: AppTheme.surfaceCard,
                          surfaceTintColor: Colors.transparent,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          onSelected: onMenuSelected,
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: RecordingCardAction.share,
                              child: Text('Share'),
                            ),
                            if (recording.type == RecordingType.video)
                              const PopupMenuItem(
                                value: RecordingCardAction.saveToGallery,
                                child: Text('Save to gallery'),
                              ),
                            const PopupMenuItem(
                              value: RecordingCardAction.rename,
                              child: Text('Rename'),
                            ),
                            const PopupMenuItem(
                              value: RecordingCardAction.delete,
                              child: Text(
                                'Delete',
                                style: TextStyle(color: Color(0xFFE05D5D)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recording.scriptTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      dateLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyLibraryState extends StatelessWidget {
  const _EmptyLibraryState({required this.onRecordPressed});

  final VoidCallback onRecordPressed;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                color: AppTheme.surfaceCard,
                borderRadius: BorderRadius.circular(32),
                border: Border.all(
                  color: AppTheme.accentOrange.withValues(alpha: 0.25),
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Icon(
                    Icons.videocam_rounded,
                    size: 46,
                    color: AppTheme.accentOrange,
                  ),
                  Positioned(
                    right: 22,
                    bottom: 22,
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: const BoxDecoration(
                        color: RecordAudioScreen.navyBackground,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.mic_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'No recordings yet',
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Record a video or audio take while reading your script from the teleprompter.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: AppTheme.textSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: onRecordPressed,
              icon: const Icon(Icons.videocam_rounded),
              label: const Text(
                'Record your first video',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.accentOrange,
                foregroundColor: AppTheme.background,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
