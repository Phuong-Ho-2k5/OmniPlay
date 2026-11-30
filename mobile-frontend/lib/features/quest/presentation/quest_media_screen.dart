import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/omni_widgets.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../catalog/models/content_summary.dart';
import '../../catalog/models/content_type.dart';
import '../../catalog/presentation/catalog_message.dart';
import '../../catalog/presentation/content_card.dart';
import '../data/quest_repository.dart';
import '../models/daily_quest.dart';

class QuestMediaScreen extends StatefulWidget {
  const QuestMediaScreen({
    super.key,
    required this.quest,
    required this.questRepository,
    required this.catalogRepository,
    required this.onOpenItem,
  });

  final DailyQuest quest;
  final QuestRepository questRepository;
  final CatalogRepository catalogRepository;
  final void Function(String id, ContentType type) onOpenItem;

  @override
  State<QuestMediaScreen> createState() => _QuestMediaScreenState();
}

class _QuestMediaScreenState extends State<QuestMediaScreen> {
  static const int _pageSize = 20;

  List<ContentSummary> _items = [];
  int _page = -1;
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  String? _message;
  String? _moreMessage;

  bool get _canLoadMore =>
      !_loading && _page >= 0 && (_page + 1) * _pageSize < _total;

  @override
  void initState() {
    super.initState();
    unawaited(_load(0, reset: true));
  }

  Future<void> _load(int page, {required bool reset}) async {
    setState(() {
      if (page == 0) {
        if (reset) {
          _items = [];
          _page = -1;
          _total = 0;
        }
        _loading = true;
        _message = null;
        _moreMessage = null;
      } else {
        _loadingMore = true;
        _moreMessage = null;
      }
    });

    try {
      final response = await widget.questRepository.getQuestMedia(
        widget.quest.id,
        page: page,
        size: _pageSize,
      );
      if (!mounted) return;
      setState(() {
        _items = page == 0 ? response.items : [..._items, ...response.items];
        _page = response.page;
        _total = response.totalElements;
        _loading = false;
        _loadingMore = false;
        _message = null;
        _moreMessage = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        if (page == 0) {
          _message = catalogErrorMessage(error);
        } else {
          _moreMessage = catalogErrorMessage(error);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.quest.title),
        actions: [
          IconButton(
            tooltip: 'Tải lại',
            icon: const Icon(Icons.refresh),
            onPressed: _loading
                ? null
                : () => unawaited(_load(0, reset: false)),
          ),
        ],
      ),
      body: SafeArea(
        child: Builder(
          builder: (context) {
            if (_loading && _items.isEmpty) {
              return const Center(child: CircularProgressIndicator());
            }
            if (_items.isEmpty) {
              if (_message != null) {
                return OmniErrorState(
                  message: _message!,
                  onRetry: () => unawaited(_load(0, reset: true)),
                );
              }
              return OmniEmptyState(
                icon: Icons.inbox_outlined,
                title: 'Chưa có nội dung phù hợp',
                subtitle:
                    'Hiện không có nội dung khả dụng nào cho nhiệm vụ này.',
                actionLabel: 'Quay lại',
                onAction: () => Navigator.of(context).pop(),
              );
            }

            return CustomScrollView(
              slivers: [
                if (_loading)
                  const SliverToBoxAdapter(child: LinearProgressIndicator()),
                if (_message != null)
                  SliverToBoxAdapter(
                    child: MaterialBanner(
                      content: Text(_message!),
                      actions: [
                        TextButton(
                          onPressed: () => unawaited(_load(0, reset: false)),
                          child: const Text('Thử lại'),
                        ),
                      ],
                    ),
                  ),
                if (widget.quest.sourceScope == QuestSourceScope.saved)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                      child: Card(
                        color: theme.colorScheme.surfaceContainerHighest,
                        child: const Padding(
                          padding: EdgeInsets.all(12),
                          child: Text(
                            'Các nội dung bạn đã lưu phù hợp với nhiệm vụ hôm nay.',
                          ),
                        ),
                      ),
                    ),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.all(12),
                  sliver: SliverList.builder(
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ContentCard(
                          item: item,
                          repository: widget.catalogRepository,
                          onTap: () => widget.onOpenItem(item.id, item.type),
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
                        if (_moreMessage != null)
                          Text(_moreMessage!, textAlign: TextAlign.center),
                        if (_loadingMore)
                          const CircularProgressIndicator()
                        else if (_canLoadMore)
                          OutlinedButton(
                            onPressed: () =>
                                unawaited(_load(_page + 1, reset: false)),
                            child: Text(
                              _moreMessage == null ? 'Tải thêm' : 'Thử lại',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
