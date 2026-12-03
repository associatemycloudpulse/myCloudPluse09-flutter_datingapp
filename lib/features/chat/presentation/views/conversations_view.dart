import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/realtime/presence.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/async_value_view.dart';
import '../../../../core/widgets/profile_avatar.dart';
import '../../../../core/widgets/state_views.dart';
import '../../domain/entities/chat.dart';
import '../../../settings/presentation/appearance_sheet.dart';
import '../../data/message_requests_store.dart';
import '../viewmodels/conversations_view_model.dart';
import '../widgets/chat_filters.dart';
import '../widgets/message_requests_sheet.dart';

class ConversationsView extends ConsumerWidget {
  const ConversationsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(conversationsViewModelProvider);
    final filter = ref.watch(chatInboxFilterProvider);
    final background = ref.watch(chatBackgroundThemeProvider);
    final accent = filter.accent;
    final online = ref.watch(presenceProvider);
    final pendingRequests = [
      for (final item in ref.watch(messageRequestsProvider).value ?? const [])
        if (item.isPending) item,
    ];
    final incomingCount = pendingRequests.where((item) => !item.outgoing).length;
    return Scaffold(
      body: ChatFilterThemeBackdrop(
        accent: accent,
        background: background,
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LargeTitle(
                'Chats',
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
                      tooltip: 'Message requests',
                      onPressed: () => MessageRequestsSheet.show(context),
                      icon: Badge(
                        isLabelVisible: incomingCount > 0,
                        label: Text('$incomingCount'),
                        child: Icon(
                          Icons.mark_email_unread_rounded,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: AsyncValueView(
                  value: value,
                  onRetry: () =>
                      ref.invalidate(conversationsViewModelProvider),
                  isEmpty: (items) => items.isEmpty,
                  empty: const EmptyView(
                    icon: Icons.chat_bubble_outline_rounded,
                    title: 'No conversations yet',
                    message: 'Match with someone to start chatting.',
                  ),
                  data: (conversations) {
                    final filtered = applyChatInboxFilter(
                      conversations: conversations,
                      filter: filter,
                      online: online,
                    );
                    final fresh = [
                      for (final c in filtered)
                        if (c.lastMessage == null) c,
                    ];
                    final active = [
                      for (final c in filtered)
                        if (c.lastMessage != null) c,
                    ];
                    void open(Conversation c) =>
                        context.go(RoutePaths.conversation(c.id));

                    if (filtered.isEmpty) {
                      return EmptyView(
                        icon: Icons.filter_alt_off_rounded,
                        title: 'Nothing in ${filter.label.toLowerCase()}',
                        message: 'Open the filter icon to change filters.',
                        action: TextButton(
                          onPressed: () => AppearanceSheet.show(context),
                          child: const Text('Open filters'),
                        ),
                      );
                    }

                    return RefreshIndicator(
                      color: filter.accent,
                      onRefresh: () =>
                          ref.refresh(conversationsViewModelProvider.future),
                      child: CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          if (fresh.isNotEmpty) ...[
                            _SectionLabel(
                              'New matches',
                              color: ChatInboxFilter.matches.accent,
                            ),
                            SliverToBoxAdapter(
                              child: SizedBox(
                                height: 150,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                  ),
                                  itemCount: fresh.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: AppSpacing.md - 4),
                                  itemBuilder: (_, i) => _NewMatchTile(
                                    conversation: fresh[i],
                                    online:
                                        online[fresh[i].otherUser.id] == true,
                                    accent: filter.accent,
                                    onTap: () => open(fresh[i]),
                                  ),
                                ),
                              ),
                            ),
                          ],
                          if (active.isNotEmpty) ...[
                            _SectionLabel('Messages', color: filter.accent),
                            SliverList.builder(
                              itemCount: active.length,
                              itemBuilder: (_, i) => _MessageRow(
                                conversation: active[i],
                                online: online[active[i].otherUser.id] == true,
                                accent: filter.accent,
                                onTap: () => open(active[i]),
                              ),
                            ),
                          ],
                          const SliverToBoxAdapter(
                            child: SizedBox(height: AppSpacing.lg),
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg - 4,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.sm + 2,
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: color),
      ),
    ),
  );
}

class _NewMatchTile extends StatelessWidget {
  const _NewMatchTile({
    required this.conversation,
    required this.online,
    required this.accent,
    required this.onTap,
  });

  final Conversation conversation;
  final bool online;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final user = conversation.otherUser;
    return Semantics(
      button: true,
      label: 'New match: ${user.displayName}. Say hello.',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: SizedBox(
          width: 88,
          child: Column(
            children: [
              SizedBox(
                width: 88,
                height: 116,
                child: Stack(
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusMd - 4,
                        ),
                        border: Border.all(color: accent, width: 2),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusMd - 6,
                        ),
                        child: ProfilePhoto(
                          name: user.displayName,
                          url: user.primaryPhotoUrl,
                          initialsSize: 32,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusMd - 6,
                          ),
                        ),
                      ),
                    ),
                    if (online)
                      const Positioned(
                        right: 6,
                        bottom: 6,
                        child: _OnlineDot(),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs + 2),
              Text(
                user.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageRow extends StatelessWidget {
  const _MessageRow({
    required this.conversation,
    required this.online,
    required this.accent,
    required this.onTap,
  });

  final Conversation conversation;
  final bool online;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = conversation.otherUser;
    final unread = conversation.unreadCount > 0;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 2,
        ),
        child: Row(
          children: [
            _OnlineAvatar(
              name: user.displayName,
              url: user.primaryPhotoUrl,
              online: online,
              accent: accent,
            ),
            const SizedBox(width: AppSpacing.md - 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.displayName,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: unread ? FontWeight.w800 : FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    conversation.lastMessage?.preview.isNotEmpty == true
                        ? conversation.lastMessage!.preview
                        : 'You matched! Say hello.',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: unread
                          ? theme.colorScheme.onSurface
                          : theme.colorScheme.onSurfaceVariant,
                      fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            if (unread)
              Badge(
                backgroundColor: accent,
                label: Text('${conversation.unreadCount}'),
              ),
          ],
        ),
      ),
    );
  }
}

class _OnlineAvatar extends StatelessWidget {
  const _OnlineAvatar({
    required this.name,
    required this.url,
    required this.online,
    required this.accent,
  });

  final String name;
  final String? url;
  final bool online;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: accent.withValues(alpha: 0.55), width: 2),
          ),
          child: ProfileAvatar(name: name, url: url, size: 60),
        ),
        if (online)
          const Positioned(right: 2, bottom: 2, child: _OnlineDot()),
      ],
    );
  }
}

class _OnlineDot extends StatelessWidget {
  const _OnlineDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: const Color(0xFF22C55E),
        shape: BoxShape.circle,
        border: Border.all(
          color: Theme.of(context).colorScheme.surface,
          width: 2,
        ),
      ),
    );
  }
}
