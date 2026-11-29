import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/omniplay_theme.dart';
import '../../../core/widgets/omni_widgets.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../catalog/presentation/catalog_message.dart';
import '../../catalog/presentation/catalog_thumbnail.dart';
import '../../saved/data/saved_repository.dart';
import '../models/listening_session.dart';
import 'player_coordinator.dart';

class NowPlayingScreen extends StatefulWidget {
  const NowPlayingScreen({
    super.key,
    required this.coordinator,
    required this.catalogRepository,
    required this.savedRepository,
    required this.onSavedChanged,
  });

  final PlayerCoordinator coordinator;
  final CatalogRepository catalogRepository;
  final SavedRepository savedRepository;
  final VoidCallback onSavedChanged;

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen> {
  double? _draggingSeconds;
  String? _loadedSavedMediaId;
  bool _saved = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    widget.coordinator.addListener(_syncSavedForActive);
    _syncSavedForActive();
  }

  @override
  void dispose() {
    widget.coordinator.removeListener(_syncSavedForActive);
    super.dispose();
  }

  void _syncSavedForActive() {
    final mediaId = widget.coordinator.activeMediaId;
    final type = widget.coordinator.activeType;
    if (mediaId == null || type == null || mediaId == _loadedSavedMediaId) {
      return;
    }
    _loadedSavedMediaId = mediaId;
    unawaited(_fetchSavedState(mediaId, type));
  }

  Future<void> _fetchSavedState(
    String mediaId,
    ListeningSessionType type,
  ) async {
    try {
      final detail = await widget.catalogRepository.detail(
        id: mediaId,
        type: type.contentType,
      );
      if (!mounted || widget.coordinator.activeMediaId != mediaId) return;
      setState(() => _saved = detail.summary.saved);
    } catch (_) {
      // Non-fatal: bookmark remains toggleable.
    }
  }

  Future<void> _toggleSaved() async {
    final mediaId = widget.coordinator.activeMediaId;
    final type = widget.coordinator.activeType;
    if (_saving || mediaId == null || type == null) return;
    setState(() => _saving = true);
    try {
      final res = await widget.savedRepository.setSaved(
        id: mediaId,
        type: type.contentType,
        saved: !_saved,
      );
      if (!mounted) return;
      setState(() => _saved = res.saved);
      widget.onSavedChanged();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(catalogErrorMessage(error))));
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  void _showQueueSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => ListenableBuilder(
        listenable: widget.coordinator,
        builder: (context, _) {
          final queue = widget.coordinator.musicQueue;
          final activeIdx = widget.coordinator.musicQueueIndex;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hàng đợi nhạc (${queue.length} bài)',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  if (queue.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Text('Chưa có bài nhạc nào trong hàng đợi.'),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: queue.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (context, index) {
                          final track = queue[index];
                          final isCurrent = index == activeIdx;
                          final numLabel = (index + 1).toString().padLeft(
                            2,
                            '0',
                          );
                          return ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            tileColor: isCurrent
                                ? OmniColors.primaryContainer
                                : OmniColors.surfaceVariant,
                            leading: Text(
                              numLabel,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: isCurrent
                                    ? OmniColors.primary
                                    : OmniColors.textSecondary,
                              ),
                            ),
                            title: Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: isCurrent
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                            subtitle: isCurrent
                                ? const Text('Đang phát')
                                : index == activeIdx + 1
                                ? const Text('Tiếp theo')
                                : null,
                            trailing: isCurrent
                                ? const Icon(
                                    Icons.graphic_eq,
                                    color: OmniColors.primary,
                                  )
                                : null,
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              unawaited(
                                widget.coordinator.jumpToQueueIndex(index),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  if (!widget.coordinator.hasNext && queue.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'Ở bài cuối hàng đợi, nút chuyển bài kế tiếp sẽ tạm khóa.',
                      style: TextStyle(
                        fontSize: 12,
                        color: OmniColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Đang nghe')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.coordinator,
          builder: (context, _) {
            final c = widget.coordinator;
            final activeType = c.activeType ?? ListeningSessionType.music;
            final snap = c.activeSession;
            final mediaId = snap?.mediaId;
            final totalSeconds = c.duration.inMilliseconds / 1000.0;
            final currentSeconds =
                _draggingSeconds ??
                (c.position.inMilliseconds / 1000.0).clamp(
                  0.0,
                  totalSeconds > 0 ? totalSeconds : 0.0,
                );

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                SegmentedButton<ListeningSessionType>(
                  segments: const [
                    ButtonSegment(
                      value: ListeningSessionType.music,
                      icon: Icon(Icons.music_note_rounded),
                      label: Text('Nhạc'),
                    ),
                    ButtonSegment(
                      value: ListeningSessionType.podcast,
                      icon: Icon(Icons.podcasts_rounded),
                      label: Text('Podcast'),
                    ),
                  ],
                  selected: {activeType},
                  onSelectionChanged: (selected) {
                    if (selected.isEmpty) return;
                    unawaited(c.switchSession(selected.first));
                  },
                ),
                const SizedBox(height: 24),
                if (mediaId == null)
                  OmniEmptyState(
                    icon: activeType == ListeningSessionType.music
                        ? Icons.music_note_rounded
                        : Icons.podcasts_rounded,
                    title: 'Chưa có phiên ${activeType.label.toLowerCase()}',
                    subtitle: 'Chọn một nội dung từ Khám phá hoặc Playlist để bắt đầu nghe.',
                    actionLabel: 'Chọn nội dung khác',
                    onAction: () => Navigator.of(context).pop(),
                  )
                else ...[
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 320),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: CatalogThumbnail(
                            repository: widget.catalogRepository,
                            path:
                                snap?.thumbnailUrl ??
                                '/media/$mediaId/thumbnail',
                            type: activeType.contentType,
                            height: 320,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              snap?.title ?? 'Đang tải…',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Phiên ${activeType.label}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: OmniColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: _saved ? 'Bỏ lưu' : 'Lưu nội dung',
                        onPressed: _saving
                            ? null
                            : () => unawaited(_toggleSaved()),
                        icon: _saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                _saved ? Icons.bookmark : Icons.bookmark_border,
                                color: _saved
                                    ? OmniColors.primary
                                    : OmniColors.textSecondary,
                                size: 28,
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (c.loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (c.errorMessage != null) ...[
                    Card(
                      color: OmniColors.dangerContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.error_outline,
                                  color: OmniColors.danger,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    c.errorMessage!,
                                    style: const TextStyle(
                                      color: OmniColors.onDangerContainer,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                if (!c.unavailable)
                                  FilledButton(
                                    onPressed: () =>
                                        unawaited(c.retryCurrent()),
                                    child: const Text('Thử lại'),
                                  ),
                                OutlinedButton(
                                  onPressed: () => Navigator.of(context).pop(),
                                  child: const Text('Chọn nội dung khác'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ] else ...[
                    Slider(
                      value: currentSeconds,
                      max: totalSeconds > 0 ? totalSeconds : 1.0,
                      onChanged: totalSeconds > 0
                          ? (v) => setState(() => _draggingSeconds = v)
                          : null,
                      onChangeEnd: totalSeconds > 0
                          ? (v) {
                              setState(() => _draggingSeconds = null);
                              unawaited(
                                c.seek(
                                  Duration(milliseconds: (v * 1000).round()),
                                ),
                              );
                            }
                          : null,
                    ),
                    Row(
                      children: [
                        Text(
                          _format(
                            Duration(
                              milliseconds: (currentSeconds * 1000).round(),
                            ),
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: OmniColors.textSecondary,
                          ),
                        ),
                        const Spacer(),
                        if (c.completed)
                          const Text(
                            'Đã hoàn thành (≥ 90%)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: OmniColors.success,
                            ),
                          )
                        else
                          Text(
                            'Độ phủ: ${c.coveragePercent}%',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: OmniColors.textSecondary,
                            ),
                          ),
                        const Spacer(),
                        Text(
                          _format(c.duration),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: OmniColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    if (activeType == ListeningSessionType.music)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton.filledTonal(
                            iconSize: 28,
                            tooltip: 'Bài trước',
                            onPressed: c.hasPrevious
                                ? () => unawaited(c.previousTrack())
                                : null,
                            icon: const Icon(Icons.skip_previous_rounded),
                          ),
                          const SizedBox(width: 20),
                          SizedBox(
                            width: 68,
                            height: 68,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                shape: const CircleBorder(),
                                padding: EdgeInsets.zero,
                              ),
                              onPressed: c.buffering
                                  ? null
                                  : () => unawaited(c.togglePlayPause()),
                              child: c.buffering
                                  ? const SizedBox(
                                      width: 26,
                                      height: 26,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: OmniColors.onPrimary,
                                      ),
                                    )
                                  : Icon(
                                      c.playing
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      size: 36,
                                    ),
                            ),
                          ),
                          const SizedBox(width: 20),
                          IconButton.filledTonal(
                            iconSize: 28,
                            tooltip: 'Bài tiếp theo',
                            onPressed: c.hasNext
                                ? () => unawaited(c.nextTrack())
                                : null,
                            icon: const Icon(Icons.skip_next_rounded),
                          ),
                        ],
                      )
                    else
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: c.ready
                                ? () => unawaited(
                                    c.seekRelative(
                                      const Duration(seconds: -15),
                                    ),
                                  )
                                : null,
                            icon: const Icon(Icons.replay_rounded, size: 18),
                            label: const Text('-15s'),
                          ),
                          const SizedBox(width: 16),
                          SizedBox(
                            width: 68,
                            height: 68,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                shape: const CircleBorder(),
                                padding: EdgeInsets.zero,
                              ),
                              onPressed: c.buffering
                                  ? null
                                  : () => unawaited(c.togglePlayPause()),
                              child: c.buffering
                                  ? const SizedBox(
                                      width: 26,
                                      height: 26,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: OmniColors.onPrimary,
                                      ),
                                    )
                                  : Icon(
                                      c.playing
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      size: 36,
                                    ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          OutlinedButton.icon(
                            onPressed: c.ready
                                ? () => unawaited(
                                    c.seekRelative(const Duration(seconds: 15)),
                                  )
                                : null,
                            icon: const Icon(Icons.forward_rounded, size: 18),
                            label: const Text('+15s'),
                          ),
                        ],
                      ),
                    const SizedBox(height: 20),
                    if (c.resumedFrom != null && !c.playing)
                      Card(
                        color: OmniColors.primaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Text(
                            'Đã khôi phục phiên ${activeType.label.toLowerCase()} tại ${_format(c.resumedFrom!)}. Nhấn Phát để nghe tiếp.',
                            style: const TextStyle(
                              color: OmniColors.onPrimaryContainer,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    if (activeType == ListeningSessionType.music &&
                        !c.hasNext) ...[
                      const SizedBox(height: 12),
                      Card(
                        color: OmniColors.surfaceVariant,
                        child: const Padding(
                          padding: EdgeInsets.all(14),
                          child: Text(
                            'Đã ở cuối hàng đợi. Chọn playlist hoặc bài nhạc khác để tiếp tục.',
                            style: TextStyle(color: OmniColors.textSecondary),
                          ),
                        ),
                      ),
                    ],
                    if (activeType == ListeningSessionType.music &&
                        c.musicQueue.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Card(
                        child: ListTile(
                          leading: const Icon(
                            Icons.queue_music_rounded,
                            color: OmniColors.primary,
                          ),
                          title: Text(
                            'Hàng đợi nhạc (${c.musicQueue.length} bài)',
                          ),
                          subtitle: c.hasNext
                              ? Text(
                                  'Tiếp theo: ${c.musicQueue[c.musicQueueIndex + 1].title}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                )
                              : const Text('Đang ở bài cuối hàng đợi'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _showQueueSheet,
                        ),
                      ),
                    ],
                    if (c.syncError != null) ...[
                      const SizedBox(height: 12),
                      Card(
                        color: OmniColors.dangerContainer,
                        child: ListTile(
                          title: Text(
                            c.syncError!,
                            style: const TextStyle(
                              color: OmniColors.onDangerContainer,
                              fontSize: 13,
                            ),
                          ),
                          trailing: TextButton(
                            onPressed: () => unawaited(c.retrySync()),
                            child: const Text('Thử lại'),
                          ),
                        ),
                      ),
                    ],
                  ],
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  String _format(Duration d) {
    final total = d.inSeconds < 0 ? 0 : d.inSeconds;
    final mins = (total ~/ 60).toString().padLeft(2, '0');
    final secs = (total % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }
}
