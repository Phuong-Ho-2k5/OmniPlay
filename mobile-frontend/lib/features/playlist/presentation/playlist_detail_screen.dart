import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/omniplay_theme.dart';
import '../../../core/widgets/omni_widgets.dart';
import '../../catalog/presentation/catalog_message.dart';
import '../../playback/presentation/player_coordinator.dart';
import '../data/playlist_repository.dart';
import '../models/playlist.dart';

class PlaylistDetailScreen extends StatefulWidget {
  const PlaylistDetailScreen({
    super.key,
    required this.repository,
    required this.playlistId,
    required this.playerCoordinator,
    this.onChanged,
  });

  final PlaylistRepository repository;
  final String playlistId;
  final PlayerCoordinator playerCoordinator;
  final VoidCallback? onChanged;

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  PlaylistDetail? _detail;
  bool _loading = true;
  bool _notFound = false;
  String? _error;
  String? _actionError;
  final Set<String> _removingMediaIds = {};

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _notFound = false;
      _actionError = null;
    });
    try {
      final detail = await widget.repository.detail(widget.playlistId);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _notFound = isUnavailableApiError(error);
        _error = _notFound
            ? 'Playlist không tồn tại hoặc đã bị xóa.'
            : catalogErrorMessage(error);
        _loading = false;
      });
    }
  }

  List<MusicQueueTrack> _availableTracks() {
    final detail = _detail;
    if (detail == null) return const [];
    return [
      for (final item in detail.items)
        if (item.available)
          MusicQueueTrack(
            mediaId: item.mediaId,
            title: item.title,
            playlistItemId: item.playlistItemId,
          ),
    ];
  }

  Future<void> _playFrom({String? mediaId}) async {
    final tracks = _availableTracks();
    if (tracks.isEmpty) return;
    final startIdx = mediaId == null
        ? 0
        : tracks.indexWhere((t) => t.mediaId == mediaId);
    await widget.playerCoordinator.playMusicQueue(
      tracks: tracks,
      startIndex: startIdx < 0 ? 0 : startIdx,
      autoPlay: true,
    );
  }

  Future<void> _removeItem(PlaylistItemSummary item) async {
    if (_removingMediaIds.contains(item.mediaId)) return;
    final confirmed = await showOmniConfirmDialog(
      context,
      title: 'Gỡ bài khỏi playlist?',
      message:
          'Bạn có chắc muốn gỡ "${item.title}" khỏi playlist này? Nhạc gốc trong kho vẫn được giữ nguyên.',
      confirmLabel: 'Gỡ khỏi playlist',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _removingMediaIds.add(item.mediaId);
      _actionError = null;
    });
    try {
      await widget.repository.removeItem(
        playlistId: widget.playlistId,
        mediaId: item.mediaId,
      );
      if (!mounted) return;
      final current = _detail;
      if (current != null) {
        setState(() {
          _detail = PlaylistDetail(
            id: current.id,
            name: current.name,
            items: current.items
                .where((e) => e.mediaId != item.mediaId)
                .toList(),
          );
        });
      }
      widget.onChanged?.call();
    } catch (error) {
      if (!mounted) return;
      setState(() => _actionError = catalogErrorMessage(error));
    } finally {
      if (mounted) {
        setState(() => _removingMediaIds.remove(item.mediaId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final availableCount = _availableTracks().length;

    return Scaffold(
      appBar: AppBar(
        title: Text(_detail?.name ?? 'Chi tiết playlist'),
        actions: [
          IconButton(
            tooltip: 'Tải lại',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loading ? null : () => unawaited(_load()),
          ),
        ],
      ),
      body: SafeArea(
        child: _loading && _detail == null
            ? const Center(child: CircularProgressIndicator())
            : _detail == null
            ? (_notFound
                  ? OmniEmptyState(
                      icon: Icons.playlist_remove_rounded,
                      title: 'Playlist không còn tồn tại',
                      subtitle: _error ?? 'Playlist này có thể đã bị xóa.',
                      actionLabel: 'Quay lại',
                      onAction: () => Navigator.of(context).pop(),
                    )
                  : OmniErrorState(
                      message: _error ?? 'Không thể tải playlist.',
                      onRetry: () => unawaited(_load()),
                    ))
            : Column(
                children: [
                  if (_loading) const LinearProgressIndicator(),
                  if (_error != null)
                    MaterialBanner(
                      content: Text(_error!),
                      actions: [
                        TextButton(
                          onPressed: () => unawaited(_load()),
                          child: const Text('Thử lại'),
                        ),
                      ],
                    ),
                  if (_actionError != null)
                    MaterialBanner(
                      content: Text(_actionError!),
                      actions: [
                        TextButton(
                          onPressed: () => setState(() => _actionError = null),
                          child: const Text('Đóng'),
                        ),
                      ],
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: OmniColors.primary,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: const Icon(
                                    Icons.queue_music_rounded,
                                    color: OmniColors.onPrimary,
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _detail!.name,
                                        style: theme.textTheme.titleLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                            ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${_detail!.items.length} bài nhạc',
                                        style: const TextStyle(
                                          color: OmniColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: availableCount > 0
                                    ? () => unawaited(_playFrom())
                                    : null,
                                icon: const Icon(Icons.play_arrow_rounded),
                                label: const Text('Phát playlist'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_detail!.items.isEmpty)
                    const Expanded(
                      child: OmniEmptyState(
                        icon: Icons.music_note_outlined,
                        title: 'Playlist chưa có bài nhạc nào',
                        subtitle: 'Mở một bài nhạc ở Khám phá rồi chọn Thêm vào playlist.',
                      ),
                    )
                  else
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                        itemCount: _detail!.items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final item = _detail!.items[index];
                          final removing = _removingMediaIds.contains(
                            item.mediaId,
                          );
                          return Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: OmniColors.primaryContainer,
                                foregroundColor: OmniColors.primary,
                                child: Text(
                                  '${index + 1}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              title: Text(
                                item.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: !item.available
                                  ? const Text(
                                      'Ngừng phục vụ',
                                      style: TextStyle(
                                        color: OmniColors.danger,
                                      ),
                                    )
                                  : null,
                              onTap: item.available
                                  ? () => unawaited(
                                      _playFrom(mediaId: item.mediaId),
                                    )
                                  : null,
                              trailing: IconButton(
                                tooltip: 'Gỡ khỏi playlist',
                                onPressed: removing
                                    ? null
                                    : () => unawaited(_removeItem(item)),
                                icon: removing
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.remove_circle_outline,
                                        color: OmniColors.danger,
                                      ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
