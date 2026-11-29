import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/profile.dart';
import 'profile_view_model.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.viewModel,
    required this.onOpenQuests,
    required this.onLogout,
  });

  final ProfileViewModel viewModel;
  final VoidCallback onOpenQuests;
  final VoidCallback onLogout;

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Đăng xuất?'),
        content: const Text(
          'Tiến độ phát hiện tại sẽ được đồng bộ trước khi đăng xuất khỏi thiết bị này.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      onLogout();
    }
  }

  String _formatVnDate(DateTime utc) {
    final vn = utc.toUtc().add(const Duration(hours: 7));
    final d = vn.day.toString().padLeft(2, '0');
    final m = vn.month.toString().padLeft(2, '0');
    return '$d/$m/${vn.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hồ sơ'),
        actions: [
          IconButton(
            tooltip: 'Tải lại',
            icon: const Icon(Icons.refresh),
            onPressed: () => unawaited(viewModel.load()),
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: viewModel,
          builder: (context, _) {
            final state = viewModel.state;
            final profile = state.profile;
            final rewards = state.rewards;

            if (state.loading && profile == null) {
              return const Center(child: CircularProgressIndicator());
            }
            if (profile == null || rewards == null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.cloud_off_outlined, size: 48),
                      const SizedBox(height: 16),
                      Text(
                        state.message ?? 'Không thể tải thông tin hồ sơ.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => unawaited(viewModel.load()),
                        child: const Text('Thử lại'),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () => unawaited(_confirmLogout(context)),
                        icon: const Icon(Icons.logout),
                        label: const Text('Đăng xuất'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final initial = profile.displayName.trim().isNotEmpty
                ? profile.displayName.trim().characters.first.toUpperCase()
                : '?';
            final badges = rewards.badges;

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                if (state.loading) const LinearProgressIndicator(),
                if (state.message != null)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(state.message!),
                    trailing: TextButton(
                      onPressed: () => unawaited(viewModel.load()),
                      child: const Text('Thử lại'),
                    ),
                  ),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: theme.colorScheme.primaryContainer,
                      child: Text(
                        initial,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.displayName,
                            style: theme.textTheme.titleLarge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            profile.email,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Card(
                  color: theme.colorScheme.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Level ${rewards.level}',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: theme.colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${rewards.totalXp} XP',
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: theme.colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        LinearProgressIndicator(
                          value: rewards.levelProgress,
                          backgroundColor: theme.colorScheme.onPrimaryContainer
                              .withValues(alpha: 0.2),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${rewards.xpInCurrentLevel}/100 XP • Còn ${rewards.xpToNextLevel} XP để đạt Level ${rewards.level + 1}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text('Huy hiệu của bạn', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final badge in badges) ...[
                  _BadgeCard(
                    badge: badge,
                    awardedDateLabel: badge.awardedAt == null
                        ? null
                        : _formatVnDate(badge.awardedAt!),
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 12),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.emoji_events_outlined),
                    title: const Text('Tiếp tục Quest hôm nay'),
                    subtitle: const Text(
                      'Hoàn thành nhiệm vụ để nhận XP và mở khóa huy hiệu.',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: onOpenQuests,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    key: const Key('auth.logout'),
                    onPressed: () => unawaited(_confirmLogout(context)),
                    icon: const Icon(Icons.logout),
                    label: const Text('Đăng xuất'),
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

class _BadgeCard extends StatelessWidget {
  const _BadgeCard({required this.badge, required this.awardedDateLabel});

  final ProfileBadge badge;
  final String? awardedDateLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unlocked = badge.unlocked;
    return Card(
      color: unlocked ? null : theme.colorScheme.surfaceContainerLow,
      child: ListTile(
        leading: Icon(
          unlocked ? Icons.workspace_premium : Icons.lock_outline,
          color: unlocked
              ? theme.colorScheme.primary
              : theme.colorScheme.onSurfaceVariant,
          size: 32,
        ),
        title: Text(badge.name),
        subtitle: Text(
          unlocked
              ? '${badge.xpThreshold} XP • Đã mở khóa ($awardedDateLabel)'
              : '${badge.xpThreshold} XP • ${badge.description}',
        ),
        trailing: unlocked
            ? Icon(Icons.check_circle, color: theme.colorScheme.primary)
            : null,
      ),
    );
  }
}
