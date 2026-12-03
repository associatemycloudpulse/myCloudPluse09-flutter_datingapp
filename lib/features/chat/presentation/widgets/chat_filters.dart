import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../domain/entities/chat.dart';

/// Inbox filters on the Chats tab — each chip has its own color theme.
enum ChatInboxFilter { all, unread, online, matches }

extension ChatInboxFilterX on ChatInboxFilter {
  String get label => switch (this) {
    ChatInboxFilter.all => 'All',
    ChatInboxFilter.unread => 'Unread',
    ChatInboxFilter.online => 'Online',
    ChatInboxFilter.matches => 'Matches',
  };

  Color get accent => switch (this) {
    ChatInboxFilter.all => const Color(0xFFFD2B7B),
    ChatInboxFilter.unread => const Color(0xFFFF7158),
    ChatInboxFilter.online => const Color(0xFF16A34A),
    ChatInboxFilter.matches => const Color(0xFF0EA5E9),
  };

  Color get softFill => accent.withValues(alpha: 0.14);
}

/// In-thread message filters — each uses a different color theme.
enum ChatMessageFilter { all, photos, gifts, calls }

extension ChatMessageFilterX on ChatMessageFilter {
  String get label => switch (this) {
    ChatMessageFilter.all => 'All',
    ChatMessageFilter.photos => 'Photos',
    ChatMessageFilter.gifts => 'Gifts',
    ChatMessageFilter.calls => 'Calls',
  };

  IconData get icon => switch (this) {
    ChatMessageFilter.all => Icons.forum_rounded,
    ChatMessageFilter.photos => Icons.photo_rounded,
    ChatMessageFilter.gifts => Icons.card_giftcard_rounded,
    ChatMessageFilter.calls => Icons.call_rounded,
  };

  Color get accent => switch (this) {
    ChatMessageFilter.all => const Color(0xFFFD2B7B),
    ChatMessageFilter.photos => const Color(0xFF8B5CF6),
    ChatMessageFilter.gifts => const Color(0xFFF59E0B),
    ChatMessageFilter.calls => const Color(0xFF06B6D4),
  };

  Color get softFill => accent.withValues(alpha: 0.14);

  bool matches(Message message) => switch (this) {
    ChatMessageFilter.all => true,
    ChatMessageFilter.photos => message.attachment != null && !message.isUnsent,
    ChatMessageFilter.gifts => message.gift != null && !message.isUnsent,
    ChatMessageFilter.calls => message.isCallEvent,
  };
}

final chatInboxFilterProvider =
    NotifierProvider<ChatInboxFilterNotifier, ChatInboxFilter>(
      ChatInboxFilterNotifier.new,
    );

class ChatInboxFilterNotifier extends Notifier<ChatInboxFilter> {
  @override
  ChatInboxFilter build() => ChatInboxFilter.all;

  void select(ChatInboxFilter filter) => state = filter;
}

final chatMessageFilterProvider =
    NotifierProvider<ChatMessageFilterNotifier, ChatMessageFilter>(
      ChatMessageFilterNotifier.new,
    );

class ChatMessageFilterNotifier extends Notifier<ChatMessageFilter> {
  @override
  ChatMessageFilter build() => ChatMessageFilter.all;

  void select(ChatMessageFilter filter) => state = filter;
}

List<Conversation> applyChatInboxFilter({
  required List<Conversation> conversations,
  required ChatInboxFilter filter,
  required Map<String, bool> online,
}) {
  return switch (filter) {
    ChatInboxFilter.all => conversations,
    ChatInboxFilter.unread => [
      for (final c in conversations)
        if (c.unreadCount > 0) c,
    ],
    ChatInboxFilter.online => [
      for (final c in conversations)
        if (online[c.otherUser.id] == true || c.otherIsOnline == true) c,
    ],
    ChatInboxFilter.matches => [
      for (final c in conversations)
        if (c.lastMessage == null) c,
    ],
  };
}

class ColorThemeFilterBar<T> extends StatelessWidget {
  const ColorThemeFilterBar({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.accentOf,
    required this.onSelected,
    this.iconOf,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final Color Function(T value) accentOf;
  final ValueChanged<T> onSelected;
  final IconData Function(T value)? iconOf;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        itemCount: values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final value = values[index];
          final selectedChip = value == selected;
          final accent = accentOf(value);
          final icon = iconOf?.call(value);
          return FilterChip(
            selected: selectedChip,
            showCheckmark: false,
            avatar: icon == null
                ? null
                : Icon(
                    icon,
                    size: 16,
                    color: selectedChip ? Colors.white : accent,
                  ),
            label: Text(
              labelOf(value),
              style: TextStyle(
                color: selectedChip ? Colors.white : accent,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            selectedColor: accent,
            backgroundColor: accent.withValues(alpha: 0.12),
            side: BorderSide(
              color: selectedChip ? accent : accent.withValues(alpha: 0.35),
            ),
            onSelected: (_) => onSelected(value),
          );
        },
      ),
    );
  }
}

/// Instagram-style background themes for Chats / conversation screens.
enum ChatBackgroundTheme { classic, sunset, ocean, midnight, aurora, peach }

extension ChatBackgroundThemeX on ChatBackgroundTheme {
  String get label => switch (this) {
    ChatBackgroundTheme.classic => 'Classic',
    ChatBackgroundTheme.sunset => 'Sunset',
    ChatBackgroundTheme.ocean => 'Ocean',
    ChatBackgroundTheme.midnight => 'Midnight',
    ChatBackgroundTheme.aurora => 'Aurora',
    ChatBackgroundTheme.peach => 'Peach',
  };

  List<Color> get colors => switch (this) {
    ChatBackgroundTheme.classic => const [
      Color(0x33FD2B7B),
      Color(0x00FFFFFF),
    ],
    ChatBackgroundTheme.sunset => const [
      Color(0x66FF7158),
      Color(0x44FD2B7B),
      Color(0x00FFFFFF),
    ],
    ChatBackgroundTheme.ocean => const [
      Color(0x660EA5E9),
      Color(0x3306B6D4),
      Color(0x00FFFFFF),
    ],
    ChatBackgroundTheme.midnight => const [
      Color(0x88231242),
      Color(0x554C1D95),
      Color(0x00FFFFFF),
    ],
    ChatBackgroundTheme.aurora => const [
      Color(0x558B5CF6),
      Color(0x4416A34A),
      Color(0x00FFFFFF),
    ],
    ChatBackgroundTheme.peach => const [
      Color(0x66FB7185),
      Color(0x44FDBA74),
      Color(0x00FFFFFF),
    ],
  };

  Color get accent => colors.first.withValues(alpha: 1);
}

final chatBackgroundThemeProvider =
    NotifierProvider<ChatBackgroundThemeNotifier, ChatBackgroundTheme>(
      ChatBackgroundThemeNotifier.new,
    );

class ChatBackgroundThemeNotifier extends Notifier<ChatBackgroundTheme> {
  @override
  ChatBackgroundTheme build() => ChatBackgroundTheme.classic;

  void select(ChatBackgroundTheme theme) => state = theme;
}

class ChatBackgroundThemeBar extends StatelessWidget {
  const ChatBackgroundThemeBar({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final ChatBackgroundTheme selected;
  final ValueChanged<ChatBackgroundTheme> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        itemCount: ChatBackgroundTheme.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final theme = ChatBackgroundTheme.values[index];
          final active = theme == selected;
          return GestureDetector(
            onTap: () => onSelected(theme),
            child: Column(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        for (final color in theme.colors)
                          color.withValues(alpha: 1),
                      ],
                    ),
                    border: Border.all(
                      color: active ? Colors.white : Colors.white54,
                      width: active ? 2.5 : 1,
                    ),
                    boxShadow: active
                        ? [
                            BoxShadow(
                              color: theme.colors.first.withValues(alpha: 0.45),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  theme.label,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                    color: active
                        ? theme.colors.first.withValues(alpha: 1)
                        : null,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Soft themed backdrop for the selected chat filter + background theme.
class ChatFilterThemeBackdrop extends StatelessWidget {
  const ChatFilterThemeBackdrop({
    super.key,
    required this.accent,
    required this.child,
    this.background,
  });

  final Color accent;
  final Widget child;
  final ChatBackgroundTheme? background;

  @override
  Widget build(BuildContext context) {
    final bg = background ?? ChatBackgroundTheme.classic;
    final scaffold = Theme.of(context).scaffoldBackgroundColor;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            ...bg.colors,
            scaffold,
          ],
        ),
      ),
      child: child,
    );
  }
}
