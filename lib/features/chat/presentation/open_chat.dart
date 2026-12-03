import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../app/router/route_names.dart';
import '../../../core/di/repository_providers.dart';
import '../../../core/errors/failure.dart';
import '../../../core/network/pagination.dart';
import '../../../core/widgets/top_snack.dart';
import '../../matches/presentation/viewmodels/matches_view_model.dart';
import '../../profile/domain/entities/user_profile.dart';
import '../../swipes/domain/entities/swipe.dart';
import '../data/message_requests_store.dart';
import '../domain/entities/message_request.dart';
import 'viewmodels/conversations_view_model.dart';
import 'widgets/message_requests_sheet.dart';

void closeOpenChatSheets() {
  final nav = rootNavigatorKey.currentState;
  if (nav == null) return;
  nav.popUntil((route) => route is! PopupRoute);
}

Future<void> goToConversation(String conversationId) async {
  closeOpenChatSheets();
  await Future<void>.delayed(const Duration(milliseconds: 50));
  final ctx = rootNavigatorKey.currentContext;
  if (ctx == null || !ctx.mounted) return;
  GoRouter.of(ctx).go(RoutePaths.conversation(conversationId));
}

Future<void> openChatWithMember(
  WidgetRef ref,
  UserProfile profile, {
  bool tryLikeBack = true,
}) async {
  final rootContext = rootNavigatorKey.currentContext;
  try {
    final matchesFuture = ref
        .read(matchRepositoryProvider)
        .getMatches(page: const PageRequest(limit: 50));
    final chatsFuture = ref
        .read(chatRepositoryProvider)
        .getConversations(page: const PageRequest(limit: 50));
    final matches = await matchesFuture;
    final chats = await chatsFuture;

    String? conversationId;
    for (final match in matches.items) {
      if (match.otherUser.id == profile.id) {
        conversationId = match.conversationId;
        break;
      }
    }
    if (conversationId == null) {
      for (final conversation in chats.items) {
        if (conversation.otherUser.id == profile.id) {
          conversationId = conversation.id;
          break;
        }
      }
    }

    if (conversationId == null && tryLikeBack) {
      try {
        final swipe = await ref.read(swipeRepositoryProvider).swipe(
          targetUserId: profile.id,
          action: SwipeAction.like,
          idempotencyKey: 'like_back_${profile.id}',
        );
        conversationId = swipe.match?.conversationId;
        if (conversationId != null) {
          ref
            ..invalidate(matchesViewModelProvider)
            ..invalidate(conversationsViewModelProvider);
          final pending = ref.read(messageRequestsProvider).value ?? const [];
          for (final request in pending) {
            if (request.otherUser.id == profile.id && request.isPending) {
              await ref
                  .read(messageRequestsProvider.notifier)
                  .accept(request.id);
            }
          }
        }
      } catch (_) {}
    }

    if (conversationId != null && conversationId.isNotEmpty) {
      await goToConversation(conversationId);
      return;
    }

    final requests = ref.read(messageRequestsProvider).value ?? const [];
    final existing = requests
        .where(
          (item) =>
              item.otherUser.id == profile.id &&
              item.status == MessageRequestStatus.pending,
        )
        .firstOrNull;

    final ctx = rootNavigatorKey.currentContext ?? rootContext;
    if (ctx == null || !ctx.mounted) return;

    if (existing != null) {
      closeOpenChatSheets();
      await Future<void>.delayed(const Duration(milliseconds: 40));
      final nextCtx = rootNavigatorKey.currentContext ?? ctx;
      if (!nextCtx.mounted) return;
      showTopSnackBar(
        nextCtx,
        existing.outgoing
            ? 'Request already sent.'
            : 'Open Message requests to accept.',
      );
      if (!existing.outgoing) {
        await MessageRequestsSheet.show(nextCtx);
      }
      return;
    }

    await SendMessageRequestSheet.show(ctx, profile);
  } catch (error) {
    final ctx = rootNavigatorKey.currentContext ?? rootContext;
    if (ctx == null || !ctx.mounted) return;
    showTopSnackBar(
      ctx,
      error is Failure ? error.message : 'Something went wrong.',
    );
  }
}
