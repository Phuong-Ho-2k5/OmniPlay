import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/omniplay_theme.dart';
import '../models/listening_session.dart';
import 'player_coordinator.dart';

class MiniPlayerBar extends StatelessWidget {
  const MiniPlayerBar({
    super.key,
    required this.coordinator,
    required this.onOpenPlayer,
  });

  final PlayerCoordinator coordinator;
  final VoidCallback onOpenPlayer;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: coordinator,
    builder: (context, _) {
      if (coordinator.miniPlayerDismissed ||
          (!coordinator.hasAnySession && coordinator.activeType == null)) {
        return const SizedBox.shrink();
      }
      final theme = Theme.of(context);
      final activeType = coordinator.activeType ?? ListeningSessionType.music;
      final snap = coordinator.activeSession;
      final mediaId = snap?.mediaId;
      final title =
          snap?.title ?? (mediaId != null ? 'Đang tải…' : 'Chưa có nội dung');
      final progress = coordinator.duration.inMilliseconds > 0
          ? (coordinator.position.inMilliseconds /
                    coordinator.duration.inMilliseconds)
                .clamp(0.0, 1.0)
          : 0.0;

      return Material(
        color: OmniColors.surface,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: OmniColors.outline)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (mediaId != null)
                LinearProgressIndicator(value: progress, minHeight: 2.5),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: onOpenPlayer,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: OmniColors.primaryContainer,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  activeType == ListeningSessionType.music
                                      ? Icons.music_note_rounded
                                      : Icons.podcasts_rounded,
                                  color: OmniColors.primary,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    Text(
                                      coordinator.errorMessage ??
                                          (coordinator.buffering
                                              ? 'Đang tải đệm…'
                                              : coordinator.playing
                                              ? 'Đang phát • ${activeType.label}'
                                              : 'Tạm dừng • ${activeType.label}'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color:
                                                coordinator.errorMessage != null
                                                ? OmniColors.danger
                                                : OmniColors.textSecondary,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (coordinator.hasMusicQueue)
                      IconButton(
                        tooltip: 'Bài trước',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.skip_previous_rounded),
                        onPressed: coordinator.hasPrevious
                            ? () => unawaited(coordinator.previousTrack())
                            : null,
                      ),
                    if (coordinator.loading || coordinator.buffering)
                      const Padding(
                        padding: EdgeInsets.all(10),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    else if (coordinator.errorMessage != null &&
                        !coordinator.unavailable)
                      IconButton.filledTonal(
                        tooltip: 'Thử lại',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.refresh_rounded),
                        onPressed: () => unawaited(coordinator.retryCurrent()),
                      )
                    else if (mediaId != null && !coordinator.unavailable)
                      IconButton.filled(
                        tooltip: coordinator.playing ? 'Tạm dừng' : 'Phát',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          coordinator.playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                        ),
                        onPressed: () =>
                            unawaited(coordinator.togglePlayPause()),
                      ),
                    if (coordinator.hasMusicQueue)
                      IconButton(
                        tooltip: 'Bài tiếp theo',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.skip_next_rounded),
                        onPressed: coordinator.hasNext
                            ? () => unawaited(coordinator.nextTrack())
                            : null,
                      ),
                    IconButton(
                      tooltip: 'Đóng trình phát nhỏ',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () =>
                          unawaited(coordinator.dismissMiniPlayer()),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
