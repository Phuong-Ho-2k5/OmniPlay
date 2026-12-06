import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omniplay_mobile/features/catalog/data/catalog_repository.dart';
import 'package:omniplay_mobile/features/catalog/models/content_detail.dart';
import 'package:omniplay_mobile/features/catalog/models/content_summary.dart';
import 'package:omniplay_mobile/features/catalog/models/content_type.dart';
import 'package:omniplay_mobile/features/playback/data/listening_session_repository.dart';
import 'package:omniplay_mobile/features/playback/data/playback_repository.dart';
import 'package:omniplay_mobile/features/playback/models/listening_session.dart';
import 'package:omniplay_mobile/features/playback/models/playback_metadata.dart';
import 'package:omniplay_mobile/features/playback/presentation/media_player_view_model.dart';
import 'package:omniplay_mobile/features/playback/presentation/player_coordinator.dart';

const _mediaId = '20000000-0000-4000-8000-000000000007';
const _streamUrl = 'https://demo.example.com/media/$_mediaId/stream';

class _PlaybackRepository implements PlaybackRepository {
  _PlaybackRepository(this.type);
  final ContentType type;

  @override
  Future<PlaybackMetadata> fetchMetadata(String mediaId) async =>
      PlaybackMetadata(
        mediaId: mediaId,
        type: type,
        durationSeconds: 24,
        resumePositionSeconds: 3,
        coveredSeconds: 0,
        completed: false,
        streamPath: '/media/$mediaId/stream',
      );

  @override
  StreamAuthRequest buildStreamRequest(String streamPath) => StreamAuthRequest(
    uri: Uri.parse('https://demo.example.com$streamPath'),
    headers: const {'Authorization': 'Bearer test-token'},
    generation: 1,
    revision: 1,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Sessions implements ListeningSessionRepository {
  Future<ListeningSessionState> Function(ListeningSessionType)? onGet;

  @override
  Future<ListeningSessionState> getSession(ListeningSessionType type) =>
      onGet?.call(type) ?? Future.value(ListeningSessionState.empty(type));

  @override
  Future<ListeningSessionState> saveSession(
    ListeningSessionType type,
    SaveListeningSessionPayload payload,
  ) async => ListeningSessionState.empty(type);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Catalog implements CatalogRepository {
  Future<ContentDetail> Function(String, ContentType)? onDetail;

  @override
  Future<ContentDetail> detail({
    required String id,
    required ContentType type,
  }) =>
      onDetail?.call(id, type) ??
      Future.value(
        ContentDetail(
          summary: ContentSummary(
            id: id,
            type: type,
            title: 'Nhạc mẫu 03',
            description: '',
            thumbnailUrl: null,
            durationSeconds: 26,
            genreIds: const [],
            saved: false,
          ),
        ),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  final loads = <Map<dynamic, dynamic>>[];

  setUp(() {
    loads.clear();
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.ryanheise.audio_session'),
      (_) async => null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.ryanheise.just_audio.methods'),
      (call) async {
        if (call.method == 'init') {
          final id = (call.arguments as Map)['id'];
          final eventChannel = 'com.ryanheise.just_audio.events.$id';
          messenger.setMockMethodCallHandler(
            MethodChannel(eventChannel),
            (_) async => null,
          );
          messenger.setMockMethodCallHandler(
            MethodChannel('com.ryanheise.just_audio.data.$id'),
            (_) async => null,
          );
          messenger.setMockMethodCallHandler(
            MethodChannel('com.ryanheise.just_audio.methods.$id'),
            (call) async {
              if (call.method == 'load') {
                loads.add(call.arguments as Map<dynamic, dynamic>);
                messenger.handlePlatformMessage(
                  eventChannel,
                  const StandardMethodCodec().encodeSuccessEnvelope({
                    'processingState': 3,
                    'updateTime': 0,
                    'updatePosition': 3000000,
                    'bufferedPosition': 24000000,
                    'duration': 24000000,
                    'currentIndex': 0,
                  }),
                  (_) {},
                );
                return {'duration': 24000000};
              }
              return <String, dynamic>{};
            },
          );
        }
        return <String, dynamic>{};
      },
    );
  });

  void expectAuthenticatedHttpsLoad() {
    expect(loads, hasLength(1));
    final source = loads.single['audioSource'] as Map;
    expect(source['uri'], _streamUrl);
    expect(source['headers'], {'Authorization': 'Bearer test-token'});
    expect(loads.single['initialPosition'], 3000000);
  }

  for (final type in ListeningSessionType.values) {
    test('coordinator loads ${type.name} over authenticated HTTPS', () async {
      final coordinator = PlayerCoordinator(
        playbackRepository: _PlaybackRepository(type.contentType),
        sessionRepository: _Sessions(),
        catalogRepository: _Catalog(),
      );
      try {
        await coordinator.openAudio(
          mediaId: _mediaId,
          type: type,
          title: 'Demo audio',
        );
        expect(coordinator.ready, isTrue);
        expect(coordinator.errorMessage, isNull);
        expectAuthenticatedHttpsLoad();
      } finally {
        coordinator.dispose();
        await Future<void>.delayed(Duration.zero);
      }
    });
  }

  test('detail player loads audio over authenticated HTTPS', () async {
    final player = MediaPlayerViewModel(
      repository: _PlaybackRepository(ContentType.podcast),
      mediaId: _mediaId,
      type: ContentType.podcast,
    );
    try {
      await player.load();
      expect(player.state.ready, isTrue);
      expectAuthenticatedHttpsLoad();
    } finally {
      player.dispose();
      await Future<void>.delayed(Duration.zero);
    }
  });

  test('restored mini player can play and then select another track', () async {
    const oldId = '20000000-0000-4000-8000-000000000006';
    const selectedId = '20000000-0000-4000-8000-000000000004';
    final sessions = _Sessions();
    sessions.onGet = (type) async => type == ListeningSessionType.music
        ? ListeningSessionState(
            type: type,
            currentMediaId: oldId,
            positionSeconds: 12,
            isPaused: true,
            queue: const [],
          )
        : ListeningSessionState.empty(type);
    final coordinator = PlayerCoordinator(
      playbackRepository: _PlaybackRepository(ContentType.music),
      sessionRepository: sessions,
      catalogRepository: _Catalog(),
    );
    try {
      await coordinator.restoreSessions();
      expect(coordinator.activeTitle, 'Nhạc mẫu 03');
      expect(coordinator.ready, isFalse);
      await coordinator.togglePlayPause();
      await Future<void>.delayed(Duration.zero);
      expect(coordinator.ready, isTrue);
      expect(coordinator.playing, isTrue);
      expect(loads.single['initialPosition'], 12000000);
      await coordinator.openAudio(
        mediaId: selectedId,
        type: ListeningSessionType.music,
        title: 'Nhạc mẫu 01',
      );
      expect(coordinator.activeTitle, 'Nhạc mẫu 01');
      expect(coordinator.activeMediaId, selectedId);
      expect(coordinator.metadata?.mediaId, selectedId);
      expect(coordinator.ready, isTrue);
    } finally {
      coordinator.dispose();
      await Future<void>.delayed(Duration.zero);
    }
  });

  for (final delayHydration in [false, true]) {
    test(
      'late ${delayHydration ? 'title' : 'session'} restore preserves selected track',
      () async {
        const oldId = '20000000-0000-4000-8000-000000000006';
        const selectedId = '20000000-0000-4000-8000-000000000004';
        final sessions = _Sessions();
        final catalog = _Catalog();
        final sessionResponse = Completer<ListeningSessionState>();
        final detailResponse = Completer<ContentDetail>();
        final hydrationStarted = Completer<void>();
        final oldSession = ListeningSessionState(
          type: ListeningSessionType.music,
          currentMediaId: oldId,
          positionSeconds: 12,
          isPaused: true,
          queue: const [],
        );
        sessions.onGet = (type) => type == ListeningSessionType.music
            ? (delayHydration
                  ? Future.value(oldSession)
                  : sessionResponse.future)
            : Future.value(ListeningSessionState.empty(type));
        if (delayHydration) {
          catalog.onDetail = (id, type) {
            hydrationStarted.complete();
            return detailResponse.future;
          };
        }
        final coordinator = PlayerCoordinator(
          playbackRepository: _PlaybackRepository(ContentType.music),
          sessionRepository: sessions,
          catalogRepository: catalog,
        );
        try {
          final restore = coordinator.restoreSessions();
          if (delayHydration) await hydrationStarted.future;
          await coordinator.openAudio(
            mediaId: selectedId,
            type: ListeningSessionType.music,
            title: 'Nhạc mẫu 01',
          );
          if (delayHydration) {
            detailResponse.complete(
              await _Catalog().detail(id: oldId, type: ContentType.music),
            );
          } else {
            sessionResponse.complete(oldSession);
          }
          await restore;
          expect(coordinator.activeMediaId, selectedId);
          expect(coordinator.activeTitle, 'Nhạc mẫu 01');
          expect(coordinator.metadata?.mediaId, selectedId);
          expect(coordinator.ready, isTrue);
        } finally {
          coordinator.dispose();
          await Future<void>.delayed(Duration.zero);
        }
      },
    );
  }
}
