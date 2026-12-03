import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../chat/presentation/widgets/chat_filters.dart';
import '../../live/presentation/widgets/live_filters.dart';

/// Color filters + themes — opened only from the filter icon.
class AppearanceSheet extends ConsumerWidget {
  const AppearanceSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const AppearanceSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chatFilter = ref.watch(chatInboxFilterProvider);
    final messageFilter = ref.watch(chatMessageFilterProvider);
    final chatTheme = ref.watch(chatBackgroundThemeProvider);
    final liveFilter = ref.watch(liveFeedFilterProvider);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.45,
      maxChildSize: 0.95,
      builder: (context, controller) {
        return ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.xl,
          ),
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
                Expanded(
                  child: Text(
                    'Filters & themes',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Chat filters',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ColorThemeFilterBar<ChatInboxFilter>(
              values: ChatInboxFilter.values,
              selected: chatFilter,
              labelOf: (item) => item.label,
              accentOf: (item) => item.accent,
              onSelected: (item) =>
                  ref.read(chatInboxFilterProvider.notifier).select(item),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Message filters',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ColorThemeFilterBar<ChatMessageFilter>(
              values: ChatMessageFilter.values,
              selected: messageFilter,
              labelOf: (item) => item.label,
              accentOf: (item) => item.accent,
              iconOf: (item) => item.icon,
              onSelected: (item) =>
                  ref.read(chatMessageFilterProvider.notifier).select(item),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Themes',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ChatBackgroundThemeBar(
              selected: chatTheme,
              onSelected: (theme) =>
                  ref.read(chatBackgroundThemeProvider.notifier).select(theme),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Live filters',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ColorThemeFilterBar<LiveFeedFilter>(
              values: LiveFeedFilter.values,
              selected: liveFilter,
              labelOf: (item) => item.label,
              accentOf: (item) => item.accent,
              iconOf: (item) => item.icon,
              onSelected: (item) =>
                  ref.read(liveFeedFilterProvider.notifier).select(item),
            ),
            const SizedBox(height: AppSpacing.lg),
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    for (final color in chatTheme.colors)
                      color.withValues(alpha: 0.85),
                    Theme.of(context).colorScheme.surface,
                  ],
                ),
                border: Border.all(
                  color: chatFilter.accent.withValues(alpha: 0.35),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Preview',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: chatFilter.accent,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${chatTheme.label} · ${chatFilter.label} · ${messageFilter.label} · Live ${liveFilter.label}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
