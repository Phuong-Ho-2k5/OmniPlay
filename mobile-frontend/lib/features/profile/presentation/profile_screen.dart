import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/omniplay_theme.dart';
import '../../../core/widgets/omni_widgets.dart';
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
    final confirmed = await showOmniConfirmDialog(
      context,
      title: 'Đăng xuất?',
      message: 'Tiến độ phát hiện tại sẽ được đồng bộ trước khi đăng xuất khỏi thiết bị này.',
      confirmLabel: 'Đăng xuất',
      destructive: true,
    );
    if (confirmed) {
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
                  color: OmniColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Level ${rewards.level}',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: OmniColors.onPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: OmniColors.onPrimary.withValues(
                                  alpha: 0.16,
                                ),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${rewards.totalXp} XP',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: OmniColors.onPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: rewards.levelProgress,
                            minHeight: 8,
                            color: OmniColors.onPrimary,
                            backgroundColor: OmniColors.onPrimary.withValues(
                              alpha: 0.25,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Còn ${rewards.xpToNextLevel} XP để đạt Level ${rewards.level + 1}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: OmniColors.onPrimary.withValues(alpha: 0.9),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Huy hiệu của bạn',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < badges.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _BadgeTile(
                          badge: badges[i],
                          awardedDateLabel: badges[i].awardedAt == null
                              ? null
                              : _formatVnDate(badges[i].awardedAt!),
                        ),
                      ),
                    ],
                  ],
                ),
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

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.badge, required this.awardedDateLabel});

  final ProfileBadge badge;
  final String? awardedDateLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unlocked = badge.unlocked;
    return Card(
      color: unlocked ? OmniColors.primaryContainer : OmniColors.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: unlocked
                    ? OmniColors.primary
                    : OmniColors.surfaceVariant,
                shape: BoxShape.circle,
              ),
              child: Icon(
                unlocked
                    ? Icons.workspace_premium_rounded
                    : Icons.lock_outline_rounded,
                color: unlocked
                    ? OmniColors.onPrimary
                    : OmniColors.textSecondary,
                size: 20,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              badge.name,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: unlocked
                    ? OmniColors.onPrimaryContainer
                    : OmniColors.textPrimary,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              '${badge.xpThreshold} XP',
              style: theme.textTheme.bodySmall?.copyWith(
                color: unlocked ? OmniColors.primary : OmniColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              unlocked ? (awardedDateLabel ?? 'Đã mở') : 'Chưa mở',
              style: const TextStyle(
                fontSize: 11,
                color: OmniColors.textSecondary,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
