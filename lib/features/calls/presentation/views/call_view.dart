import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/di/repository_providers.dart';
import '../../../../core/widgets/modal_sheet_guard.dart';
import '../../../../core/widgets/profile_avatar.dart';
import '../../../chat/presentation/viewmodels/conversation_view_model.dart';
import '../../../store/domain/entities/store.dart';
import '../../domain/entities/call.dart';
import '../viewmodels/active_call_controller.dart';

class CallView extends ConsumerWidget {
  const CallView({super.key, required this.callId});

  final String callId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(activeCallProvider);
    final controller = ref.read(activeCallProvider.notifier);
    final call = state.call;
    final theme = Theme.of(context);

    ref.listen(activeCallProvider, (previous, next) {
      if (previous?.isActive == true && !next.isActive && context.mounted) {
        if (context.canPop()) context.pop();
      }
    });

    if (call == null || call.id != callId) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  state.statusLabel ?? 'Call ended',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                FilledButton(
                  onPressed: () {
                    if (context.canPop()) context.pop();
                  },
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final peer = ref.watch(conversationViewModelProvider(call.conversationId));
    final peerName =
        peer.value?.conversation.otherUser.displayName ?? 'Call';
    final peerPhoto = peer.value?.conversation.otherUser.primaryPhotoUrl;

    final isVideo = call.type == CallType.video;
    final title = switch (state.phase) {
      CallPhase.incomingRinging => 'Incoming call',
      CallPhase.outgoingRinging => 'Calling…',
      CallPhase.connecting => 'Connecting…',
      CallPhase.inCall => state.elapsedLabel,
      CallPhase.ending => 'Ending…',
      CallPhase.idle => 'Call',
    };

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (isVideo && state.phase == CallPhase.inCall)
            _VideoStage(
              engine: controller.engine.engine,
              remoteUids: state.remoteUids,
              channelName: state.credentials?.channelName,
              cameraOn: state.cameraOn,
              remoteCameraOn: state.remoteCameraOn,
              peerName: peerName,
              peerPhoto: peerPhoto,
            )
          else
            ColoredBox(
              color: const Color(0xFF121212),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ProfileAvatar(name: peerName, url: peerPhoto, size: 112),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      peerName,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                    if (state.statusLabel != null &&
                        state.phase != CallPhase.inCall) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        state.statusLabel!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: () async {
                          await controller.hangUp();
                          if (context.mounted && context.canPop()) {
                            context.pop();
                          }
                        },
                        icon: const Icon(Icons.close, color: Colors.white),
                      ),
                      const Spacer(),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            isVideo ? 'Video' : 'Voice',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                          if (state.phase == CallPhase.inCall)
                            Text(
                              state.elapsedLabel,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: Colors.white,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  const Spacer(),
                  if (state.phase == CallPhase.incomingRinging)
                    _IncomingActions(
                      onReject: () async {
                        await controller.reject();
                        if (context.mounted && context.canPop()) {
                          context.pop();
                        }
                      },
                      onAccept: controller.accept,
                    )
                  else
                    _InCallActions(
                      muted: state.muted,
                      cameraOn: state.cameraOn,
                      showCamera: isVideo,
                      giftBusy: state.giftBusy,
                      onMute: controller.toggleMute,
                      onCamera: controller.toggleCamera,
                      onSwitchCamera: isVideo ? controller.switchCamera : null,
                      onGift: state.giftBusy
                          ? null
                          : () => _openGiftSheet(
                              context,
                              ref,
                              controller,
                            ),
                      onHangUp: () async {
                        await controller.hangUp();
                        if (context.mounted && context.canPop()) {
                          context.pop();
                        }
                      },
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openGiftSheet(
    BuildContext context,
    WidgetRef ref,
    ActiveCallController controller,
  ) {
    return ModalSheetGuard.showOnce(
      key: 'call_gift_$callId',
      open: () async {
        final store = ref.read(storeRepositoryProvider);
        final catalog = await store.catalog();
        final wallet = await store.wallet();
        final gifts = catalog
            .where((item) => item.kind == StoreItemKind.gift)
            .toList();
        if (gifts.isEmpty || !context.mounted) return;
        final selected = await showModalBottomSheet<StoreItem>(
          context: context,
          builder: (sheetContext) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                const ListTile(
                  title: Text('Send a gift'),
                  subtitle: Text(
                    'Buy with coins first if it is not free.',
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
                      gift.isFreeGift || wallet.ownsGift(gift.id)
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
        if (selected == null || !context.mounted) return;
        if (!selected.isFreeGift && !wallet.ownsGift(selected.id)) {
          try {
            await store.buyWithCoins(itemId: selected.id);
          } catch (_) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Buy coins / this gift in Store first.'),
                ),
              );
            }
            return;
          }
        }
        await controller.sendGift(selected.id);
      },
    );
  }
}

class _VideoStage extends StatelessWidget {
  const _VideoStage({
    required this.engine,
    required this.remoteUids,
    required this.channelName,
    required this.cameraOn,
    required this.remoteCameraOn,
    required this.peerName,
    required this.peerPhoto,
  });

  final RtcEngine? engine;
  final Set<int> remoteUids;
  final String? channelName;
  final bool cameraOn;
  final bool remoteCameraOn;
  final String peerName;
  final String? peerPhoto;

  @override
  Widget build(BuildContext context) {
    final rtc = engine;
    if (rtc == null) {
      return _CameraOffStage(name: peerName, photo: peerPhoto, local: false);
    }
    final remote = remoteUids.isEmpty ? null : remoteUids.first;
    final showRemoteVideo =
        remote != null && channelName != null && remoteCameraOn;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (showRemoteVideo)
          AgoraVideoView(
            controller: VideoViewController.remote(
              rtcEngine: rtc,
              canvas: VideoCanvas(uid: remote),
              connection: RtcConnection(channelId: channelName),
            ),
          )
        else
          _CameraOffStage(name: peerName, photo: peerPhoto, local: false),
        Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 72, 16, 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 110,
                height: 160,
                child: cameraOn
                    ? AgoraVideoView(
                        controller: VideoViewController(
                          rtcEngine: rtc,
                          canvas: const VideoCanvas(uid: 0),
                        ),
                      )
                    : _CameraOffStage(
                        name: 'You',
                        photo: null,
                        local: true,
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CameraOffStage extends StatelessWidget {
  const _CameraOffStage({
    required this.name,
    required this.photo,
    required this.local,
  });

  final String name;
  final String? photo;
  final bool local;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF1A1A1A),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ProfileAvatar(name: name, url: photo, size: local ? 56 : 96),
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.videocam_off, color: Colors.white70, size: 18),
                const SizedBox(width: 6),
                Text(
                  local ? 'Camera off' : 'Camera off',
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _IncomingActions extends StatelessWidget {
  const _IncomingActions({required this.onReject, required this.onAccept});

  final VoidCallback onReject;
  final VoidCallback onAccept;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _RoundAction(
          color: Colors.redAccent,
          icon: Icons.call_end,
          label: 'Decline',
          onTap: onReject,
        ),
        _RoundAction(
          color: Colors.green,
          icon: Icons.call,
          label: 'Accept',
          onTap: onAccept,
        ),
      ],
    );
  }
}

class _InCallActions extends StatelessWidget {
  const _InCallActions({
    required this.muted,
    required this.cameraOn,
    required this.showCamera,
    required this.onMute,
    required this.onCamera,
    required this.onHangUp,
    this.giftBusy = false,
    this.onSwitchCamera,
    this.onGift,
  });

  final bool muted;
  final bool cameraOn;
  final bool showCamera;
  final bool giftBusy;
  final VoidCallback onMute;
  final VoidCallback onCamera;
  final VoidCallback onHangUp;
  final VoidCallback? onSwitchCamera;
  final VoidCallback? onGift;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _RoundAction(
          color: muted ? AppColors.primary : Colors.black,
          icon: muted ? Icons.mic_off : Icons.mic,
          label: muted ? 'Unmute' : 'Mute',
          onTap: onMute,
        ),
        if (showCamera)
          _RoundAction(
            color: cameraOn ? Colors.black : AppColors.primary,
            icon: cameraOn ? Icons.videocam : Icons.videocam_off,
            label: 'Camera',
            onTap: onCamera,
          ),
        if (onSwitchCamera != null)
          _RoundAction(
            color: Colors.black,
            icon: Icons.cameraswitch,
            label: 'Flip',
            onTap: onSwitchCamera!,
          ),
        if (onGift != null)
          _RoundAction(
            color: giftBusy ? Colors.black54 : Colors.black,
            icon: Icons.card_giftcard,
            label: giftBusy ? 'Sending' : 'Gift',
            onTap: onGift!,
          ),
        _RoundAction(
          color: Colors.red.shade700,
          icon: Icons.call_end,
          label: 'End',
          onTap: onHangUp,
        ),
      ],
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.color,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: color,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 64,
              height: 64,
              child: Icon(icon, color: Colors.white),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(label, style: const TextStyle(color: Colors.white70)),
      ],
    );
  }
}
