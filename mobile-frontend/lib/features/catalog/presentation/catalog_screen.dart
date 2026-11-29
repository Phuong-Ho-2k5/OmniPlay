import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../mystery/data/mystery_box_repository.dart';
import '../../mystery/presentation/mystery_box_filter_screen.dart';
import '../../playback/models/playback_report.dart';
import '../../playback/presentation/media_player_view_model.dart';
import '../../playback/presentation/mini_player_bar.dart';
import '../../playback/presentation/player_coordinator.dart';
import '../../playlist/data/playlist_repository.dart';
import '../../playlist/presentation/cleanup_suggestions_screen.dart';
import '../../playlist/presentation/playlist_detail_screen.dart';
import '../../playlist/presentation/playlists_screen.dart';
import '../../playlist/presentation/playlists_view_model.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../profile/presentation/profile_view_model.dart';
import '../../quest/data/quest_repository.dart';
import '../../quest/models/daily_quest.dart';
import '../../quest/presentation/quest_media_screen.dart';
import '../../quest/presentation/quests_screen.dart';
import '../../quest/presentation/quests_view_model.dart';
import '../../saved/data/saved_repository.dart';
import '../../saved/presentation/saved_screen.dart';
import '../../saved/presentation/saved_view_model.dart';
import '../data/catalog_repository.dart';
import '../models/content_type.dart';
import 'catalog_view_model.dart';
import 'content_card.dart';
import 'content_detail_screen.dart';

typedef PlayerViewModelFactory = MediaPlayerViewModel Function({
  required String mediaId,
  required ContentType type,
  Future<void> Function()? onBeforeVideoPlay,
  String? Function(DateTime nowUtc)? activeQuestSetId,
  void Function(List<QuestProgressUpdate> updates)? onQuestUpdates,
});

typedef PlayerCoordinatorFactory = PlayerCoordinator Function({
  String? Function(DateTime nowUtc)? activeQuestSetId,
  void Function(List<QuestProgressUpdate> updates)? onQuestUpdates,
});

/// A session owns its entire navigation stack, including detail routes, tabs, and mini player.
class CatalogSession extends StatefulWidget {
  const CatalogSession({
    super.key,
    required this.repository,
    required this.savedRepository,
    required this.playlistRepository,
    required this.questRepository,
    required this.mysteryBoxRepository,
    required this.createViewModel,
    required this.createSavedViewModel,
    required this.createPlaylistsViewModel,
    required this.createQuestsViewModel,
    required this.createProfileViewModel,
    required this.createPlayerViewModel,
    required this.createPlayerCoordinator,
    required this.onLogout,
  });
  final CatalogRepository repository;
  final SavedRepository savedRepository;
  final PlaylistRepository playlistRepository;
  final QuestRepository questRepository;
  final MysteryBoxRepository mysteryBoxRepository;
  final CatalogViewModel Function() createViewModel;
  final SavedViewModel Function() createSavedViewModel;
  final PlaylistsViewModel Function() createPlaylistsViewModel;
  final QuestsViewModel Function() createQuestsViewModel;
  final ProfileViewModel Function() createProfileViewModel;
  final PlayerViewModelFactory createPlayerViewModel;
  final PlayerCoordinatorFactory createPlayerCoordinator;
  final VoidCallback onLogout;
  @override
  State<CatalogSession> createState() => _CatalogSessionState();
}

class _CatalogSessionState extends State<CatalogSession> {
  final _navigator = GlobalKey<NavigatorState>();
  late final PlayerCoordinator _coordinator;
  late final SavedViewModel _savedViewModel;
  late final PlaylistsViewModel _playlistsViewModel;
  late final QuestsViewModel _questsViewModel;
  late final ProfileViewModel _profileViewModel;
  final ValueNotifier<int> _tabIndex = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _savedViewModel = widget.createSavedViewModel();
    _playlistsViewModel = widget.createPlaylistsViewModel();
    _questsViewModel = widget.createQuestsViewModel();
    _profileViewModel = widget.createProfileViewModel();
    _coordinator = widget.createPlayerCoordinator(
      activeQuestSetId: _questsViewModel.activeQuestSetIdFor,
      onQuestUpdates: _questsViewModel.applyProgressUpdates,
    );
    unawaited(_coordinator.restoreSessions());
  }

  MediaPlayerViewModel _createPlayerViewModel({
    required String mediaId,
    required ContentType type,
    Future<void> Function()? onBeforeVideoPlay,
    String? Function(DateTime nowUtc)? activeQuestSetId,
    void Function(List<QuestProgressUpdate> updates)? onQuestUpdates,
  }) => widget.createPlayerViewModel(
    mediaId: mediaId,
    type: type,
    onBeforeVideoPlay: onBeforeVideoPlay,
    activeQuestSetId: activeQuestSetId ?? _questsViewModel.activeQuestSetIdFor,
    onQuestUpdates: onQuestUpdates ?? _questsViewModel.applyProgressUpdates,
  );

  @override
  void dispose() {
    _tabIndex.dispose();
    _profileViewModel.dispose();
    _questsViewModel.dispose();
    _playlistsViewModel.dispose();
    _savedViewModel.dispose();
    _coordinator.dispose();
    super.dispose();
  }

  void _openDetail(String id, ContentType type) {
    _navigator.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => ContentDetailScreen(
          repository: widget.repository,
          savedRepository: widget.savedRepository,
          onSavedChanged: () => unawaited(_savedViewModel.refresh()),
          playlistRepository: widget.playlistRepository,
          onPlaylistsChanged: () => unawaited(_playlistsViewModel.refresh()),
          id: id,
          type: type,
          genres: const [],
          createPlayerViewModel: _createPlayerViewModel,
          playerCoordinator: _coordinator,
        ),
      ),
    );
  }

  void _openPlaylist(String playlistId) {
    _navigator.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => PlaylistDetailScreen(
          repository: widget.playlistRepository,
          playlistId: playlistId,
          playerCoordinator: _coordinator,
          onChanged: () => unawaited(_playlistsViewModel.refresh()),
        ),
      ),
    );
  }

  void _openCleanupSuggestions() {
    _navigator.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => CleanupSuggestionsScreen(
          repository: widget.playlistRepository,
          playlistNames: {
            for (final p in _playlistsViewModel.state.items) p.id: p.name,
          },
          onChanged: () => unawaited(_playlistsViewModel.refresh()),
        ),
      ),
    );
  }

  void _openQuestMedia(DailyQuest quest) {
    _navigator.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => QuestMediaScreen(
          quest: quest,
          questRepository: widget.questRepository,
          catalogRepository: widget.repository,
          onOpenItem: _openDetail,
        ),
      ),
    );
  }

  void _openMysteryBox() {
    _navigator.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => MysteryBoxFilterScreen(
          mysteryRepository: widget.mysteryBoxRepository,
          catalogRepository: widget.repository,
          savedRepository: widget.savedRepository,
          onOpenItem: _openDetail,
          onSavedChanged: () => unawaited(_savedViewModel.refresh()),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => NavigatorPopHandler<void>(
    onPopWithResult: (_) => _navigator.currentState!.pop(),
    child: Column(
      children: [
        Expanded(
          child: Navigator(
            key: _navigator,
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (_) => ValueListenableBuilder<int>(
                valueListenable: _tabIndex,
                builder: (context, index, _) => IndexedStack(
                  index: index,
                  children: [
                    CatalogScreen(
                      repository: widget.repository,
                      savedRepository: widget.savedRepository,
                      onSavedChanged: () =>
                          unawaited(_savedViewModel.refresh()),
                      playlistRepository: widget.playlistRepository,
                      onPlaylistsChanged: () =>
                          unawaited(_playlistsViewModel.refresh()),
                      createViewModel: widget.createViewModel,
                      createPlayerViewModel: _createPlayerViewModel,
                      playerCoordinator: _coordinator,
                      onOpenMysteryBox: _openMysteryBox,
                      onLogout: widget.onLogout,
                    ),
                    SavedScreen(
                      viewModel: _savedViewModel,
                      catalogRepository: widget.repository,
                      onOpenItem: _openDetail,
                      onLogout: widget.onLogout,
                    ),
                    PlaylistsScreen(
                      viewModel: _playlistsViewModel,
                      onOpenPlaylist: _openPlaylist,
                      onOpenCleanupSuggestions: _openCleanupSuggestions,
                      onLogout: widget.onLogout,
                    ),
                    QuestsScreen(
                      viewModel: _questsViewModel,
                      onOpenQuestMedia: _openQuestMedia,
                      onLogout: widget.onLogout,
                    ),
                    ProfileScreen(
                      viewModel: _profileViewModel,
                      onOpenQuests: () {
                        _tabIndex.value = 3;
                        unawaited(_questsViewModel.ensureToday());
                      },
                      onLogout: widget.onLogout,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        MiniPlayerBar(
          coordinator: _coordinator,
          onOpenDetail: (mediaId, sessionType) =>
              _openDetail(mediaId, sessionType.contentType),
        ),
        ValueListenableBuilder<int>(
          valueListenable: _tabIndex,
          builder: (context, index, _) => NavigationBar(
            selectedIndex: index,
            onDestinationSelected: (next) {
              if (_navigator.currentState?.canPop() ?? false) {
                _navigator.currentState!.popUntil((route) => route.isFirst);
              }
              _tabIndex.value = next;
              if (next == 1) {
                unawaited(_savedViewModel.refresh());
              } else if (next == 2) {
                unawaited(_playlistsViewModel.refresh());
              } else if (next == 3) {
                unawaited(_questsViewModel.ensureToday());
              } else if (next == 4) {
                unawaited(_profileViewModel.load());
              }
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.explore_outlined),
                selectedIcon: Icon(Icons.explore),
                label: 'Khám phá',
              ),
              NavigationDestination(
                icon: Icon(Icons.bookmark_border),
                selectedIcon: Icon(Icons.bookmark),
                label: 'Đã lưu',
              ),
              NavigationDestination(
                icon: Icon(Icons.queue_music_outlined),
                selectedIcon: Icon(Icons.queue_music),
                label: 'Playlist',
              ),
              NavigationDestination(
                icon: Icon(Icons.emoji_events_outlined),
                selectedIcon: Icon(Icons.emoji_events),
                label: 'Quest',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Hồ sơ',
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({
    super.key,
    required this.repository,
    required this.savedRepository,
    required this.onSavedChanged,
    required this.playlistRepository,
    required this.onPlaylistsChanged,
    required this.createViewModel,
    required this.createPlayerViewModel,
    required this.playerCoordinator,
    required this.onOpenMysteryBox,
    required this.onLogout,
  });
  final CatalogRepository repository;
  final SavedRepository savedRepository;
  final VoidCallback onSavedChanged;
  final PlaylistRepository playlistRepository;
  final VoidCallback onPlaylistsChanged;
  final CatalogViewModel Function() createViewModel;
  final PlayerViewModelFactory createPlayerViewModel;
  final PlayerCoordinator playerCoordinator;
  final VoidCallback onOpenMysteryBox;
  final VoidCallback onLogout;
  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  late final CatalogViewModel _viewModel;
  final TextEditingController _search = TextEditingController();
  @override
  void initState() {
    super.initState();
    _viewModel = widget.createViewModel();
    unawaited(_viewModel.loadInitial());
  }

  @override
  void dispose() {
    _viewModel.dispose();
    _search.dispose();
    super.dispose();
  }

  void _clear() {
    _search.clear();
    unawaited(_viewModel.clearFilters());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Khám phá'),
      actions: [
        IconButton(
          key: const Key('auth.logout'),
          tooltip: 'Đăng xuất',
          icon: const Icon(Icons.logout),
          onPressed: widget.onLogout,
        ),
      ],
    ),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) {
          final state = _viewModel.state;
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Card(
                        color: Theme.of(context).colorScheme.primaryContainer,
                        child: ListTile(
                          leading: const Icon(Icons.auto_awesome),
                          title: const Text('Để bất ngờ chọn thay bạn'),
                          subtitle: const Text('Khám phá Mystery Box'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: widget.onOpenMysteryBox,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _search,
                        onChanged: _viewModel.setKeyword,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          labelText: 'Tìm theo tiêu đề',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: IconButton(
                            tooltip: 'Xóa từ khóa',
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _search.clear();
                              _viewModel.setKeyword('');
                            },
                          ),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            ChoiceChip(
                              label: const Text('Tất cả'),
                              selected: state.query.type == null,
                              onSelected: (_) => _viewModel.setType(null),
                            ),
                            for (final type in ContentType.values)
                              Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: ChoiceChip(
                                  label: Text(type.label),
                                  selected: state.query.type == type,
                                  onSelected: (_) => _viewModel.setType(type),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        key: ValueKey(state.query.genreId),
                        initialValue: state.query.genreId ?? '',
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Thể loại',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('Tất cả thể loại'),
                          ),
                          for (final genre in state.genres)
                            DropdownMenuItem(
                              value: genre.id,
                              child: Text(genre.name),
                            ),
                        ],
                        onChanged: (value) =>
                            _viewModel.setGenre(value == '' ? null : value),
                      ),
                      if (state.loadingGenres)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: LinearProgressIndicator(),
                        ),
                      if (state.genresMessage != null)
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Chưa tải được thể loại. Bạn vẫn có thể xem danh mục.',
                              ),
                            ),
                            TextButton(
                              onPressed: _viewModel.loadGenres,
                              child: const Text('Thử lại'),
                            ),
                          ],
                        ),
                      if (state.query.type == ContentType.post &&
                          state.query.genreId != null)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text(
                            'Post không có thể loại. Bỏ bộ lọc thể loại để xem bài viết.',
                          ),
                        ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _clear,
                          child: const Text('Xóa bộ lọc'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (state.loading && state.items.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (state.items.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          state.message == null
                              ? Icons.search_off
                              : Icons.cloud_off_outlined,
                          size: 48,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          state.message ?? 'Không có nội dung phù hợp. Hãy đổi từ khóa hoặc bộ lọc.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        if (state.message != null)
                          FilledButton(
                            onPressed: _viewModel.retry,
                            child: const Text('Thử lại'),
                          )
                        else
                          TextButton(
                            onPressed: _clear,
                            child: const Text('Xóa bộ lọc'),
                          ),
                      ],
                    ),
                  ),
                )
              else ...[
                if (state.loading)
                  const SliverToBoxAdapter(child: LinearProgressIndicator()),
                if (state.message != null)
                  SliverToBoxAdapter(
                    child: ListTile(
                      title: Text(state.message!),
                      trailing: TextButton(
                        onPressed: _viewModel.retry,
                        child: const Text('Thử lại'),
                      ),
                    ),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  sliver: SliverList.builder(
                    itemCount: state.items.length,
                    itemBuilder: (context, index) {
                      final item = state.items[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ContentCard(
                          key: ValueKey('${item.type.apiValue}:${item.id}'),
                          item: item,
                          repository: widget.repository,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => ContentDetailScreen(
                                repository: widget.repository,
                                savedRepository: widget.savedRepository,
                                onSavedChanged: () {
                                  widget.onSavedChanged();
                                  unawaited(_viewModel.retry());
                                },
                                playlistRepository: widget.playlistRepository,
                                onPlaylistsChanged: widget.onPlaylistsChanged,
                                id: item.id,
                                type: item.type,
                                genres: state.genres,
                                createPlayerViewModel:
                                    widget.createPlayerViewModel,
                                playerCoordinator: widget.playerCoordinator,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        if (state.moreMessage != null)
                          Text(state.moreMessage!, textAlign: TextAlign.center),
                        if (state.loadingMore)
                          const CircularProgressIndicator()
                        else if (state.canLoadMore)
                          OutlinedButton(
                            onPressed: _viewModel.loadMore,
                            child: Text(
                              state.moreMessage == null
                                  ? 'Tải thêm'
                                  : 'Thử lại',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    ),
  );
}
