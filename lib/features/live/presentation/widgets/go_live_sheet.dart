import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/di/repository_providers.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/widgets/modal_sheet_guard.dart';
import '../../../../core/widgets/top_snack.dart';
import '../../../auth/presentation/viewmodels/session_view_model.dart';
import '../../../settings/presentation/account_sheets.dart';
import '../../data/repositories/demo_feed_live_repository.dart';
import '../../domain/entities/live_stream.dart';
import '../viewmodels/live_feed_view_model.dart';
import '../viewmodels/pending_live_start.dart';
import 'live_filters.dart';

class GoLiveSheet extends ConsumerStatefulWidget {
  const GoLiveSheet({super.key});

  static Future<void> show(BuildContext context) {
    return ModalSheetGuard.showModalOnce<void>(
      context: context,
      key: 'go_live',
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const GoLiveSheet(),
    );
  }

  @override
  ConsumerState<GoLiveSheet> createState() => _GoLiveSheetState();
}

class _GoLiveSheetState extends ConsumerState<GoLiveSheet> {
  final _title = TextEditingController();
  var _busy = false;
  var _category = LiveFeedFilter.dating;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _enterRoom(LiveStartResult result) async {
    ref.read(pendingLiveStartProvider.notifier).set(
      PendingLiveStart(
        streamId: result.stream.id,
        stream: result.stream,
        credentials: result.credentials,
      ),
    );
    ref.invalidate(liveFeedViewModelProvider);
    if (!mounted) return;
    Navigator.pop(context);
    if (!mounted) return;
    context.push(RoutePaths.liveRoom(result.stream.id));
  }

  Future<LiveStartResult?> _resumeExistingLive(String? myUserId) async {
    final repo = ref.read(liveRepositoryProvider);
    // Feed may be demo-only — resume looks at real API lives.
    final streams = repo is DemoFeedLiveRepository
        ? await repo.listApiStreams(limit: 50)
        : await repo.listStreams(limit: 50);
    final mine = [
      for (final stream in streams)
        if (myUserId != null &&
            stream.hostId == myUserId &&
            stream.status == 'live')
          stream,
    ];
    if (mine.isEmpty) return null;
    final stream = mine.first;
    final credentials = await repo.renewToken(stream.id);
    return LiveStartResult(stream: stream, credentials: credentials);
  }

  Future<void> _start() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      showTopSnackBar(context, 'Add a title for your live.');
      return;
    }
    setState(() => _busy = true);
    final repo = ref.read(liveRepositoryProvider);
    final me = ref.read(sessionViewModelProvider).value?.userId;
    try {
      final result = await repo.startStream(
        title: title,
        category: _category.label,
      );
      if (!mounted) return;
      await _enterRoom(result);
    } on Failure catch (error) {
      if (!mounted) return;
      final alreadyLive = error.details.any((d) => d.reason == 'ALREADY_LIVE');
      if (alreadyLive) {
        try {
          final existing = await _resumeExistingLive(me);
          if (existing != null) {
            try {
              await repo.endStream(existing.stream.id);
            } catch (_) {}
            final restarted = await repo.startStream(
              title: title,
              category: _category.label,
            );
            if (!mounted) return;
            await _enterRoom(restarted);
            return;
          }
        } catch (_) {}
        if (!mounted) return;
        showFailure(
          context,
          const Failure(
            ErrorCode.conflict,
            message:
                'You already have a live room. Wait a moment and try again, '
                'or reopen Live from the feed.',
          ),
        );
      } else {
        showFailure(context, error);
      }
    } catch (error) {
      if (!mounted) return;
      showFailure(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final categories = LiveFeedFilter.values
        .where((item) => item != LiveFeedFilter.all)
        .toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg + bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Go Live',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Pick a color-themed category, then start your room.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: _title,
              enabled: !_busy,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Title',
                hintText: 'Ask me anything…',
              ),
              onSubmitted: (_) => _busy ? null : _start(),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Category',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in categories)
                  FilterChip(
                    selected: _category == item,
                    showCheckmark: false,
                    avatar: Icon(
                      item.icon,
                      size: 16,
                      color: _category == item ? Colors.white : item.accent,
                    ),
                    label: Text(
                      item.label,
                      style: TextStyle(
                        color: _category == item ? Colors.white : item.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    selectedColor: item.accent,
                    backgroundColor: item.accent.withValues(alpha: 0.12),
                    side: BorderSide(
                      color: _category == item
                          ? item.accent
                          : item.accent.withValues(alpha: 0.35),
                    ),
                    onSelected: _busy
                        ? null
                        : (_) => setState(() => _category = item),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _category.accent,
                foregroundColor: Colors.white,
              ),
              onPressed: _busy ? null : _start,
              icon: _busy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : const Icon(Icons.videocam_rounded),
              label: Text(_busy ? 'Starting…' : 'Start live'),
            ),
          ],
        ),
      ),
    );
  }
}
