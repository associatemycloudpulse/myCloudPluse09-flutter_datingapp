import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/di/repository_providers.dart';
import '../../../../core/network/pagination.dart';
import '../../../../core/widgets/profile_avatar.dart';
import '../../../../core/widgets/top_snack.dart';
import '../../../discovery/presentation/widgets/profile_card.dart';
import '../../../matches/presentation/viewmodels/matches_view_model.dart';
import '../../../profile/domain/entities/user_profile.dart';
import '../../../swipes/domain/entities/swipe.dart';
import '../../data/message_requests_store.dart';
import '../../domain/entities/message_request.dart';
import '../open_chat.dart';
import '../viewmodels/conversations_view_model.dart';

class MessageRequestsSheet extends ConsumerWidget {
  const MessageRequestsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const MessageRequestsSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(messageRequestsProvider);
    final pending = [
      for (final item in value.value ?? const <MessageRequest>[])
        if (item.isPending) item,
    ];
    final incoming = [for (final item in pending) if (!item.outgoing) item];
    final outgoing = [for (final item in pending) if (item.outgoing) item];

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.5,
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
            Text(
              'Message requests',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Incoming',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            if (incoming.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Text('No incoming requests.'),
              )
            else
              for (final request in incoming)
                _RequestTile(request: request, incoming: true),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Sent',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            if (outgoing.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Text('No sent requests.'),
              )
            else
              for (final request in outgoing)
                _RequestTile(request: request, incoming: false),
          ],
        );
      },
    );
  }
}

class _RequestTile extends ConsumerWidget {
  const _RequestTile({required this.request, required this.incoming});

  final MessageRequest request;
  final bool incoming;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = request.otherUser;
    return Card(
      margin: const EdgeInsets.only(top: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: ProfileAvatar(
                name: user.displayName,
                url: user.primaryPhotoUrl,
                size: 48,
              ),
              title: Text(user.displayName),
              onTap: () => ProfileDetailsSheet.show(
                context,
                user,
                onMessage: () => openChatWithMember(
                  ref,
                  user,
                  tryLikeBack: incoming,
                ),
              ),
            ),
            if (incoming)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => ref
                          .read(messageRequestsProvider.notifier)
                          .decline(request.id),
                      child: const Text('Delete'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => _accept(context, ref),
                      child: const Text('Accept'),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _accept(BuildContext context, WidgetRef ref) async {
    await ref.read(messageRequestsProvider.notifier).accept(request.id);
    String? conversationId;
    try {
      final swipe = await ref.read(swipeRepositoryProvider).swipe(
        targetUserId: request.otherUser.id,
        action: SwipeAction.like,
        idempotencyKey: 'req_accept_${request.otherUser.id}',
      );
      conversationId = swipe.match?.conversationId;
    } catch (_) {}

    if (conversationId == null) {
      final matches = await ref
          .read(matchRepositoryProvider)
          .getMatches(page: const PageRequest(limit: 50));
      conversationId = matches.items
          .where((match) => match.otherUser.id == request.otherUser.id)
          .map((match) => match.conversationId)
          .firstOrNull;
    }

    ref
      ..invalidate(matchesViewModelProvider)
      ..invalidate(conversationsViewModelProvider);

    final nav = rootNavigatorKey.currentState;
    nav?.popUntil((route) => route is! PopupRoute);
    await Future<void>.delayed(const Duration(milliseconds: 40));
    final ctx = rootNavigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) return;

    if (conversationId != null) {
      GoRouter.of(ctx).go(RoutePaths.conversation(conversationId));
      return;
    }

    showTopSnackBar(
      ctx,
      'Request accepted. Chat unlocks when you match with ${request.otherUser.displayName}.',
    );
  }
}

class SendMessageRequestSheet extends ConsumerStatefulWidget {
  const SendMessageRequestSheet({super.key, required this.profile});

  final UserProfile profile;

  static Future<void> show(BuildContext context, UserProfile profile) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => SendMessageRequestSheet(profile: profile),
    );
  }

  @override
  ConsumerState<SendMessageRequestSheet> createState() =>
      _SendMessageRequestSheetState();
}

class _SendMessageRequestSheetState
    extends ConsumerState<SendMessageRequestSheet> {
  final _controller = TextEditingController(text: 'Hi! Wanted to say hello.');
  var _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    setState(() => _busy = true);
    try {
      await ref.read(messageRequestsProvider.notifier).sendRequest(
        otherUser: widget.profile,
        preview: text,
      );
      if (!mounted) return;
      Navigator.pop(context);
      showTopSnackBar(
        rootNavigatorKey.currentContext ?? context,
        'Message request sent.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg + bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Message request',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Send a message request to ${profile.displayName}.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _controller,
            maxLength: 200,
            maxLines: 3,
            enabled: !_busy,
            decoration: const InputDecoration(
              labelText: 'Your message',
              hintText: 'Say hi…',
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: _busy ? null : _send,
            icon: const Icon(Icons.send_rounded),
            label: Text(_busy ? 'Sending…' : 'Send request'),
          ),
        ],
      ),
    );
  }
}
