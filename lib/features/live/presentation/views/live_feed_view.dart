import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/async_value_view.dart';
import '../../../../core/widgets/profile_avatar.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../chat/presentation/widgets/chat_filters.dart';
import '../../../settings/presentation/account_sheets.dart';
import '../../../settings/presentation/appearance_sheet.dart';
import '../../domain/entities/live_stream.dart';
import '../viewmodels/live_feed_view_model.dart';
import '../widgets/demo_live_video.dart';
import '../widgets/go_live_sheet.dart';
import '../widgets/live_filters.dart';

class LiveFeedView extends ConsumerWidget {
  const LiveFeedView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(liveFeedViewModelProvider);
    final filter = ref.watch(liveFeedFilterProvider);
    final background = ref.watch(chatBackgroundThemeProvider);
    final accent = filter.accent;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => GoLiveSheet.show(context),
        backgroundColor: accent,
        foregroundColor: AppColors.white,
        icon: const Icon(Icons.videocam_rounded),
        label: const Text('Go Live'),
      ),
      body: ChatFilterThemeBackdrop(
        accent: accent,
        background: background,
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LargeTitle(
                'Live',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Filters & themes',
                      onPressed: () => AppearanceSheet.show(context),
                      icon: Icon(
                        Icons.filter_alt_rounded,
                        color: accent,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Go Live',
                      onPressed: () => GoLiveSheet.show(context),
                      icon: Icon(
                        Icons.videocam_outlined,
                        color: accent,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Notifications',
                      onPressed: () => NotificationSettingsSheet.show(context),
                      icon: const Badge(
                        smallSize: 8,
                        child: Icon(Icons.notifications_outlined),
                      ),
                    ),
                  ],
                ),
              ),
              LiveColorThemeFilterBar(
                selected: filter,
                onSelected: (item) =>
                    ref.read(liveFeedFilterProvider.notifier).select(item),
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: AsyncValueView(
                  value: value,
                  onRetry: () =>
                      ref.read(liveFeedViewModelProvider.notifier).refresh(),
                  isEmpty: (items) => items.isEmpty,
                  empty: EmptyView(
                    icon: Icons.videocam_outlined,
                    title: 'No one is live',
                    message: 'Be the first — tap Go Live to start a stream.',
                    action: FilledButton.icon(
                      onPressed: () => GoLiveSheet.show(context),
                      icon: const Icon(Icons.videocam_rounded),
                      label: const Text('Go Live'),
                    ),
                  ),
                  data: (streams) {
                    final filtered = [
                      for (final stream in streams)
                        if (filter.matches(stream)) stream,
                    ];
                    if (filtered.isEmpty) {
                      return EmptyView(
                        icon: Icons.filter_alt_off_rounded,
                        title: 'Nothing in ${filter.label}',
                        message: 'Try another color filter, or go live yourself.',
                        action: TextButton(
                          onPressed: () => ref
                              .read(liveFeedFilterProvider.notifier)
                              .select(LiveFeedFilter.all),
                          child: const Text('Show all lives'),
                        ),
                      );
                    }
                    return RefreshIndicator(
                      color: accent,
                      onRefresh: () => ref
                          .read(liveFeedViewModelProvider.notifier)
                          .refresh(),
                      child: CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.md,
                              AppSpacing.sm,
                              AppSpacing.md,
                              96,
                            ),
                            sliver: SliverGrid(
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: AppSpacing.md,
                                crossAxisSpacing: AppSpacing.md,
                                childAspectRatio: 0.72,
                              ),
                              delegate: SliverChildBuilderDelegate(
                                (context, index) => _LiveCard(
                                  stream: filtered[index],
                                  accent: accent,
                                ),
                                childCount: filtered.length,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiveCard extends StatelessWidget {
  const _LiveCard({required this.stream, required this.accent});

  final LiveStreamCard stream;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(RoutePaths.liveRoom(stream.id)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (stream.videoUrl case final videoUrl?
                when videoUrl.isNotEmpty)
              DemoLiveVideo(
                url: videoUrl,
                fallbackName: stream.hostName,
                fallbackUrl: stream.thumbnailUrl ?? stream.hostPhotoUrl,
                muted: true,
              )
            else
              ProfilePhoto(
                name: stream.hostName,
                url: stream.thumbnailUrl ?? stream.hostPhotoUrl,
                borderRadius: BorderRadius.zero,
              ),
            const DecoratedBox(
              decoration: BoxDecoration(gradient: AppColors.photoScrim),
            ),
            Positioned(
              top: 10,
              left: 10,
              child: Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: Text(
                        'LIVE',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Text(
                        _formatViewers(stream.viewerCount),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    stream.hostName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    stream.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _formatViewers(int count) {
    if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(count >= 10000 ? 0 : 1)}k';
    }
    return '$count';
  }
}
