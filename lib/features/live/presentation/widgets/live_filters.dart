import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../domain/entities/live_stream.dart';

/// Live feed filters — each chip uses a different color theme.
enum LiveFeedFilter { all, dating, lifestyle, music, fitness, social }

extension LiveFeedFilterX on LiveFeedFilter {
  String get label => switch (this) {
    LiveFeedFilter.all => 'All',
    LiveFeedFilter.dating => 'Dating',
    LiveFeedFilter.lifestyle => 'Lifestyle',
    LiveFeedFilter.music => 'Music',
    LiveFeedFilter.fitness => 'Fitness',
    LiveFeedFilter.social => 'Social',
  };

  String? get category => switch (this) {
    LiveFeedFilter.all => null,
    LiveFeedFilter.dating => 'Dating',
    LiveFeedFilter.lifestyle => 'Lifestyle',
    LiveFeedFilter.music => 'Music',
    LiveFeedFilter.fitness => 'Fitness',
    LiveFeedFilter.social => 'Social',
  };

  Color get accent => switch (this) {
    LiveFeedFilter.all => const Color(0xFFFD2B7B),
    LiveFeedFilter.dating => const Color(0xFFE11D48),
    LiveFeedFilter.lifestyle => const Color(0xFF0EA5E9),
    LiveFeedFilter.music => const Color(0xFF8B5CF6),
    LiveFeedFilter.fitness => const Color(0xFF16A34A),
    LiveFeedFilter.social => const Color(0xFFF59E0B),
  };

  IconData get icon => switch (this) {
    LiveFeedFilter.all => Icons.live_tv_rounded,
    LiveFeedFilter.dating => Icons.favorite_rounded,
    LiveFeedFilter.lifestyle => Icons.spa_rounded,
    LiveFeedFilter.music => Icons.music_note_rounded,
    LiveFeedFilter.fitness => Icons.fitness_center_rounded,
    LiveFeedFilter.social => Icons.groups_rounded,
  };

  bool matches(LiveStreamCard stream) {
    final category = this.category;
    if (category == null) return true;
    return stream.category.toLowerCase() == category.toLowerCase();
  }
}

final liveFeedFilterProvider =
    NotifierProvider<LiveFeedFilterNotifier, LiveFeedFilter>(
      LiveFeedFilterNotifier.new,
    );

class LiveFeedFilterNotifier extends Notifier<LiveFeedFilter> {
  @override
  LiveFeedFilter build() => LiveFeedFilter.all;

  void select(LiveFeedFilter filter) => state = filter;
}

class LiveColorThemeFilterBar extends StatelessWidget {
  const LiveColorThemeFilterBar({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final LiveFeedFilter selected;
  final ValueChanged<LiveFeedFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        itemCount: LiveFeedFilter.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final value = LiveFeedFilter.values[index];
          final selectedChip = value == selected;
          final accent = value.accent;
          return FilterChip(
            selected: selectedChip,
            showCheckmark: false,
            avatar: Icon(
              value.icon,
              size: 16,
              color: selectedChip ? Colors.white : accent,
            ),
            label: Text(
              value.label,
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

class LiveFilterThemeBackdrop extends StatelessWidget {
  const LiveFilterThemeBackdrop({
    super.key,
    required this.accent,
    required this.child,
  });

  final Color accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: 0.10),
            Theme.of(context).scaffoldBackgroundColor,
          ],
          stops: const [0, 0.22],
        ),
      ),
      child: child,
    );
  }
}
