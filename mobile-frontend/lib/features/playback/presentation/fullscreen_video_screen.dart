import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import 'media_player_view_model.dart';

class FullscreenVideoScreen extends StatefulWidget {
  const FullscreenVideoScreen({super.key, required this.viewModel});

  final MediaPlayerViewModel viewModel;

  @override
  State<FullscreenVideoScreen> createState() => _FullscreenVideoScreenState();
}

class _FullscreenVideoScreenState extends State<FullscreenVideoScreen> {
  bool _showControls = true;
  double? _draggingSeconds;

  @override
  void initState() {
    super.initState();
    unawaited(
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]),
    );
    unawaited(
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
    );
  }

  @override
  void dispose() {
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    unawaited(
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]),
    );
    super.dispose();
  }

  String _format(Duration d) {
    final total = d.inSeconds < 0 ? 0 : d.inSeconds;
    final mins = (total ~/ 60).toString().padLeft(2, '0');
    final secs = (total % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final state = widget.viewModel.state;
        final controller = widget.viewModel.videoController;
        if (state.message != null) {
          return SafeArea(
            child: Stack(
              children: [
                Positioned(
                  top: 12,
                  left: 12,
                  child: IconButton(
                    tooltip: 'Thoát toàn màn hình',
                    color: Colors.white,
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          state.unavailable || state.fileMissing
                              ? Icons.error_outline_rounded
                              : Icons.wifi_off_rounded,
                          color: Colors.white70,
                          size: 40,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          state.message!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 12,
                          children: [
                            if (!state.unavailable && !state.fileMissing)
                              FilledButton.icon(
                                onPressed: () =>
                                    unawaited(widget.viewModel.retry()),
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Thử lại'),
                              ),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(color: Colors.white54),
                              ),
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text('Quay lại'),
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
        if (controller == null) {
          return SafeArea(
            child: Stack(
              children: [
                Positioned(
                  top: 12,
                  left: 12,
                  child: IconButton(
                    tooltip: 'Thoát toàn màn hình',
                    color: Colors.white,
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
              ],
            ),
          );
        }
        final totalSeconds = state.duration.inMilliseconds / 1000.0;
        final currentSeconds =
            _draggingSeconds ??
            (state.position.inMilliseconds / 1000.0).clamp(
              0.0,
              totalSeconds > 0 ? totalSeconds : 0.0,
            );

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _showControls = !_showControls),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: AspectRatio(
                  aspectRatio: controller.value.aspectRatio > 0
                      ? controller.value.aspectRatio
                      : 16 / 9,
                  child: VideoPlayer(controller),
                ),
              ),
              if (state.buffering)
                const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
              if (_showControls) ...[
                Positioned(
                  top: 12,
                  left: 12,
                  child: SafeArea(
                    child: IconButton(
                      tooltip: 'Thoát toàn màn hình',
                      color: Colors.white,
                      icon: const Icon(Icons.arrow_back_rounded),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
                if (!state.buffering)
                  Center(
                    child: IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                        foregroundColor: Colors.white,
                      ),
                      iconSize: 44,
                      tooltip: state.playing ? 'Tạm dừng' : 'Phát',
                      onPressed: () =>
                          unawaited(widget.viewModel.togglePlayPause()),
                      icon: Icon(
                        state.playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                    ),
                  ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 12,
                  child: SafeArea(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Text(
                            _format(
                              Duration(
                                milliseconds: (currentSeconds * 1000).round(),
                              ),
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                          Expanded(
                            child: Slider(
                              value: currentSeconds,
                              max: totalSeconds > 0 ? totalSeconds : 1.0,
                              activeColor: Colors.white,
                              inactiveColor: Colors.white38,
                              onChanged: totalSeconds > 0
                                  ? (v) => setState(() => _draggingSeconds = v)
                                  : null,
                              onChangeEnd: totalSeconds > 0
                                  ? (v) {
                                      setState(() => _draggingSeconds = null);
                                      unawaited(
                                        widget.viewModel.seek(
                                          Duration(
                                            milliseconds: (v * 1000).round(),
                                          ),
                                        ),
                                      );
                                    }
                                  : null,
                            ),
                          ),
                          Text(
                            _format(state.duration),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Thu nhỏ',
                            color: Colors.white,
                            icon: const Icon(Icons.fullscreen_exit_rounded),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
}
