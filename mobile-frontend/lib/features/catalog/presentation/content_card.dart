import 'package:material_ui/material_ui.dart';

import '../../../core/theme/omniplay_theme.dart';
import '../data/catalog_repository.dart';
import '../models/content_summary.dart';
import 'catalog_thumbnail.dart';

class ContentCard extends StatelessWidget {
  const ContentCard({
    super.key,
    required this.item,
    required this.repository,
    required this.onTap,
    this.savedOverride,
    this.saving = false,
    this.onToggleSaved,
  });
  final ContentSummary item;
  final CatalogRepository repository;
  final VoidCallback onTap;
  final bool? savedOverride;
  final bool saving;
  final VoidCallback? onToggleSaved;

  @override
  Widget build(BuildContext context) {
    final saved = savedOverride ?? item.saved;
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CatalogThumbnail(
              repository: repository,
              path: item.thumbnailUrl,
              type: item.type,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: OmniColors.primaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          item.type.label,
                          style: const TextStyle(
                            color: OmniColors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (item.durationLabel != null) ...[
                        const SizedBox(width: 8),
                        Text(
                          item.durationLabel!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: OmniColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                      const Spacer(),
                      if (onToggleSaved != null)
                        IconButton(
                          tooltip: saved ? 'Bỏ lưu' : 'Lưu nội dung',
                          visualDensity: VisualDensity.compact,
                          onPressed: saving ? null : onToggleSaved,
                          icon: saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  saved
                                      ? Icons.bookmark
                                      : Icons.bookmark_border,
                                  color: saved
                                      ? OmniColors.primary
                                      : OmniColors.textSecondary,
                                  size: 22,
                                ),
                        )
                      else if (saved)
                        const Tooltip(
                          message: 'Đã lưu',
                          child: Icon(
                            Icons.bookmark,
                            size: 20,
                            color: OmniColors.primary,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: OmniColors.textPrimary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (item.description?.isNotEmpty ?? false) ...[
                    const SizedBox(height: 6),
                    Text(
                      item.description!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: OmniColors.textSecondary,
                        height: 1.4,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
