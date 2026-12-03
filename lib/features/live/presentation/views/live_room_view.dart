import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/di/repository_providers.dart';
import '../../../../core/widgets/modal_sheet_guard.dart';
import '../../../../core/widgets/profile_avatar.dart';
import '../../../../core/widgets/top_snack.dart';
import '../../../settings/presentation/account_sheets.dart';
import '../../../store/domain/entities/store.dart';
import '../../../store/presentation/store_sheet.dart';
import '../viewmodels/live_room_view_model.dart';
import '../widgets/demo_live_video.dart';

class LiveRoomView extends ConsumerStatefulWidget {
  const LiveRoomView({super.key, required this.streamId});

  final String streamId;

  @override
  ConsumerState<LiveRoomView> createState() => _LiveRoomViewState();
}

class _LiveRoomViewState extends ConsumerState<LiveRoomView> {
  final _input = TextEditingController();
  var _exiting = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _exitRoom({required bool endAsHost}) async {
    if (_exiting) return;
    _exiting = true;
    final controller = ref.read(
      liveRoomViewModelProvider(widget.streamId).notifier,
    );
    await controller.leave(endAsHost: endAsHost);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveRoomViewModelProvider(widget.streamId));
    final controller = ref.read(
      liveRoomViewModelProvider(widget.streamId).notifier,
    );
    final theme = Theme.of(context);
    final stream = state.stream;

    ref.listen(liveRoomViewModelProvider(widget.streamId), (prev, next) {
      if (next.error != null && next.error != prev?.error && context.mounted) {
        showTopSnackBar(context, next.error!);
      }
      if (next.ended && !(prev?.ended ?? false) && context.mounted) {
        showTopSnackBar(context, next.statusLabel ?? 'Live ended');
      }
    });

    if (state.loading && stream == null) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (stream == null) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  state.error ?? 'Stream unavailable',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                FilledButton(
                  onPressed: () => context.pop(),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || _exiting) return;
        await _exitRoom(endAsHost: state.isHost);
      },
      child: Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          _LiveVideoStage(
            engine: controller.engine.engine,
            remoteUids: state.remoteUids,
            channelName: state.credentials?.channelName,
            isHost: state.isHost,
            hostName: stream.hostName,
            hostPhoto: stream.hostPhotoUrl ?? stream.thumbnailUrl,
            fallbackUrl: stream.thumbnailUrl ?? stream.hostPhotoUrl,
            demoVideoUrl: stream.isDemo ? stream.videoUrl : null,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x66000000),
                  Color(0x00000000),
                  Color(0xCC000000),
                ],
                stops: [0, 0.35, 1],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    0,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: state.isHost ? 'Leave room' : 'Leave',
                        onPressed: () => _exitRoom(endAsHost: state.isHost),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                        ),
                      ),
                      ProfileAvatar(
                        name: stream.hostName,
                        url: stream.hostPhotoUrl,
                        size: 40,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              stream.hostName,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              stream.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (state.isHost && !state.ended)
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFE11D48),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () => _exitRoom(endAsHost: true),
                          child: const Text(
                            'End Live',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        )
                      else
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            child: Text(
                              state.ended ? 'ENDED' : 'LIVE',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    0,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black45,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.remove_red_eye_outlined,
                              size: 14,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${state.viewerCount}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Icon(
                              state.likedByMe
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              size: 14,
                              color: state.likedByMe
                                  ? const Color(0xFFFD2B7B)
                                  : Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${state.likes}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                SizedBox(
                  height: 180,
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    itemCount: state.comments.length,
                    itemBuilder: (context, index) {
                      final comment = state.comments[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '${comment.userName} ',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              TextSpan(
                                text: comment.text,
                                style: const TextStyle(color: Colors.white70),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (!state.ended && !state.kicked)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      AppSpacing.md,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _input,
                            enabled: stream.allowComments,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              hintText: stream.allowComments
                                  ? 'Say something…'
                                  : 'Comments off',
                              hintStyle: const TextStyle(color: Colors.white54),
                              filled: true,
                              fillColor: Colors.white12,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(28),
                                borderSide: BorderSide.none,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                            onSubmitted: (_) => _send(controller),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          onPressed: () => controller.sendLike(),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white24,
                          ),
                          icon: Icon(
                            state.likedByMe
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            color: state.likedByMe
                                ? const Color(0xFFFD2B7B)
                                : Colors.white,
                          ),
                        ),
                        IconButton.filled(
                          onPressed: () => _showNotifications(state),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white24,
                          ),
                          icon: const Badge(
                            smallSize: 8,
                            child: Icon(
                              Icons.notifications_outlined,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        IconButton.filled(
                          onPressed: !stream.allowGifts || state.giftBusy
                              ? null
                              : () => _openGift(controller),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white24,
                          ),
                          icon: const Icon(
                            Icons.card_giftcard,
                            color: Colors.white,
                          ),
                        ),
                        IconButton.filled(
                          onPressed: stream.allowComments
                              ? () => _send(controller)
                              : null,
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.primary,
                          ),
                          icon: const Icon(Icons.send, color: Colors.white),
                        ),
                      ],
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

  void _send(LiveRoomViewModel controller) {
    final text = _input.text;
    _input.clear();
    controller.sendComment(text);
  }

  Future<void> _showNotifications(LiveRoomState state) async {
    await ModalSheetGuard.showOnce(
      key: 'live_notifications_${widget.streamId}',
      open: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        backgroundColor: Theme.of(context).colorScheme.surface,
        builder: (sheetContext) {
          final theme = Theme.of(sheetContext);
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Live activity',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Likes, gifts, and viewer updates for this room.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: AppColors.primary.withValues(
                        alpha: 0.12,
                      ),
                      child: const Icon(
                        Icons.favorite,
                        color: AppColors.primary,
                      ),
                    ),
                    title: Text(
                      'Likes on this stream',
                      style: TextStyle(color: theme.colorScheme.onSurface),
                    ),
                    subtitle: Text(
                      '${state.likes} reactions so far',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: AppColors.primary.withValues(
                        alpha: 0.12,
                      ),
                      child: const Icon(
                        Icons.visibility,
                        color: AppColors.primary,
                      ),
                    ),
                    title: Text(
                      '${state.viewerCount} watching now',
                      style: TextStyle(color: theme.colorScheme.onSurface),
                    ),
                    subtitle: Text(
                      'Updates live via socket',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.white,
                    ),
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const Text('Got it'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openGift(LiveRoomViewModel controller) async {
    await ModalSheetGuard.showOnce(
      key: 'live_gift_${widget.streamId}',
      open: () async {
        final room = ref.read(liveRoomViewModelProvider(widget.streamId));
        final demo = room.stream?.isDemo == true;
        List<StoreItem> gifts;
        StoreWallet wallet;
        if (demo) {
          // Instant local gifts — no API wait in demo Live.
          gifts = const [
            StoreItem(
              id: 'gift_wave',
              name: 'Wave',
              kind: StoreItemKind.gift,
              priceCoins: 0,
              emoji: '👋',
              giftCategory: 'FREE',
            ),
            StoreItem(
              id: 'gift_rose',
              name: 'Rose',
              kind: StoreItemKind.gift,
              priceCoins: 0,
              emoji: '🌹',
              giftCategory: 'POPULAR',
            ),
            StoreItem(
              id: 'gift_teddy',
              name: 'Teddy',
              kind: StoreItemKind.gift,
              priceCoins: 0,
              emoji: '🧸',
              giftCategory: 'POPULAR',
            ),
            StoreItem(
              id: 'gift_crown',
              name: 'Crown',
              kind: StoreItemKind.gift,
              priceCoins: 0,
              emoji: '👑',
              giftCategory: 'PREMIUM',
            ),
            StoreItem(
              id: 'gift_heart',
              name: 'Heart',
              kind: StoreItemKind.gift,
              priceCoins: 0,
              emoji: '💖',
              giftCategory: 'POPULAR',
            ),
          ];
          wallet = const StoreWallet(coinBalance: 999, giftInventory: []);
        } else {
          final store = ref.read(storeRepositoryProvider);
          final catalog = await store.catalog();
          wallet = await store.wallet();
          gifts = catalog
              .where((item) => item.kind == StoreItemKind.gift)
              .toList();
        }
        if (!mounted) return;
        if (gifts.isEmpty) {
          await StoreSheet.show(context);
          return;
        }
        final selected = await showModalBottomSheet<StoreItem>(
          context: context,
          builder: (sheetContext) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                ListTile(
                  title: const Text('Send a gift'),
                  subtitle: Text(
                    demo
                        ? 'Demo gifts — tap to send instantly'
                        : 'Uses your wallet / gift inventory',
                  ),
                ),
                for (final gift in gifts)
                  ListTile(
                    leading: Text(
                      gift.displayGlyph,
                      style: const TextStyle(fontSize: 28),
                    ),
                    title: Text(gift.name),
                    subtitle: Text(
                      demo || gift.isFreeGift || wallet.ownsGift(gift.id)
                          ? 'Ready to send'
                          : (gift.priceLabel ??
                              '${gift.priceCoins ?? 0} coins'),
                    ),
                    onTap: () => Navigator.pop(sheetContext, gift),
                  ),
              ],
            ),
          ),
        );
        if (selected == null || !mounted) return;
        if (!demo &&
            !selected.isFreeGift &&
            !wallet.ownsGift(selected.id)) {
          final store = ref.read(storeRepositoryProvider);
          try {
            await store.buyWithCoins(itemId: selected.id);
          } catch (_) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Buy coins / this gift in Store first.'),
                ),
              );
              await StoreSheet.show(context);
            }
            return;
          }
        }
        try {
          await controller.sendGift(
            selected.id,
            giftName: selected.name,
            emoji: selected.displayGlyph,
          );
        } catch (error) {
          if (mounted) showFailure(context, error);
        }
      },
    );
  }
}

class _LiveVideoStage extends StatelessWidget {
  const _LiveVideoStage({
    required this.engine,
    required this.remoteUids,
    required this.channelName,
    required this.isHost,
    required this.hostName,
    required this.hostPhoto,
    required this.fallbackUrl,
    this.demoVideoUrl,
  });

  final RtcEngine? engine;
  final Set<int> remoteUids;
  final String? channelName;
  final bool isHost;
  final String hostName;
  final String? hostPhoto;
  final String? fallbackUrl;
  final String? demoVideoUrl;

  @override
  Widget build(BuildContext context) {
    final demoUrl = demoVideoUrl;
    if (demoUrl != null && demoUrl.isNotEmpty) {
      return DemoLiveVideo(
        url: demoUrl,
        fallbackName: hostName,
        fallbackUrl: fallbackUrl ?? hostPhoto,
        muted: false,
      );
    }

    final rtc = engine;
    if (rtc == null || channelName == null) {
      return ProfilePhoto(
        name: hostName,
        url: fallbackUrl ?? hostPhoto,
        borderRadius: BorderRadius.zero,
        initialsSize: 64,
      );
    }

    if (isHost) {
      return AgoraVideoView(
        controller: VideoViewController(
          rtcEngine: rtc,
          canvas: const VideoCanvas(uid: 0),
        ),
      );
    }

    final remote = remoteUids.isEmpty ? null : remoteUids.first;
    if (remote == null) {
      return ProfilePhoto(
        name: hostName,
        url: fallbackUrl ?? hostPhoto,
        borderRadius: BorderRadius.zero,
        initialsSize: 64,
      );
    }

    return AgoraVideoView(
      controller: VideoViewController.remote(
        rtcEngine: rtc,
        canvas: VideoCanvas(uid: remote),
        connection: RtcConnection(channelId: channelName),
      ),
    );
  }
}
