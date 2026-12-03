import '../../features/calls/domain/entities/call.dart';
import '../../features/chat/domain/entities/chat.dart';
import '../../features/platform/domain/platform_models.dart';

sealed class ChatEvent {
  const ChatEvent();
}

class SocketConnected extends ChatEvent {
  const SocketConnected();
}

class SessionLost extends ChatEvent {
  const SessionLost();
}

class MessageArrived extends ChatEvent {
  const MessageArrived(this.message);

  final Message message;
}

class MessagesRead extends ChatEvent {
  const MessagesRead({
    required this.conversationId,
    required this.readerId,
    required this.upToMessageId,
  });

  final String conversationId;
  final String readerId;
  final String upToMessageId;
}

class TypingChanged extends ChatEvent {
  const TypingChanged({
    required this.conversationId,
    required this.userId,
    required this.isTyping,
  });

  final String conversationId;
  final String userId;
  final bool isTyping;
}

class MatchArrived extends ChatEvent {
  const MatchArrived();
}

class MatchRemoved extends ChatEvent {
  const MatchRemoved({required this.matchId, required this.conversationId});

  final String matchId;
  final String conversationId;
}

class EntitlementChanged extends ChatEvent {
  const EntitlementChanged();
}

class PresenceChanged extends ChatEvent {
  const PresenceChanged({required this.userId, required this.isOnline});

  final String userId;
  final bool isOnline;
}

class ConversationDeleted extends ChatEvent {
  const ConversationDeleted({required this.conversationId});

  final String conversationId;
}

class MessageDeleted extends ChatEvent {
  const MessageDeleted({
    required this.conversationId,
    required this.messageId,
  });

  final String conversationId;
  final String messageId;
}

class MessageUnsent extends ChatEvent {
  const MessageUnsent({
    required this.conversationId,
    required this.messageId,
    required this.message,
  });

  final String conversationId;
  final String messageId;
  final Message message;
}

class CallIncoming extends ChatEvent {
  const CallIncoming(this.call);

  final CallSession call;
}

class CallAccepted extends ChatEvent {
  const CallAccepted(this.call);

  final CallSession call;
}

class CallRejected extends ChatEvent {
  const CallRejected(this.call);

  final CallSession call;
}

class CallCancelled extends ChatEvent {
  const CallCancelled(this.call);

  final CallSession call;
}

class CallEnded extends ChatEvent {
  const CallEnded(this.call);

  final CallSession call;
}

class CallMissed extends ChatEvent {
  const CallMissed(this.call);

  final CallSession call;
}

class CallBusy extends ChatEvent {
  const CallBusy(this.call);

  final CallSession call;
}

class NotificationArrived extends ChatEvent {
  const NotificationArrived(this.notification);

  final InboxNotification notification;
}

/// Lobby: a host started streaming (after `live:subscribe`).
class LiveStarted extends ChatEvent {
  const LiveStarted({
    required this.streamId,
    required this.title,
    this.hostId,
    this.hostName,
  });

  final String streamId;
  final String title;
  final String? hostId;
  final String? hostName;
}

class LiveEndedEvent extends ChatEvent {
  const LiveEndedEvent({required this.streamId, this.reason});

  final String streamId;
  final String? reason;
}

class LiveViewerCountChanged extends ChatEvent {
  const LiveViewerCountChanged({
    required this.streamId,
    required this.viewerCount,
  });

  final String streamId;
  final int viewerCount;
}

class LiveCommentArrived extends ChatEvent {
  const LiveCommentArrived({
    required this.streamId,
    required this.commentId,
    required this.userId,
    required this.userName,
    required this.text,
    required this.timestamp,
    this.userPhotoUrl,
  });

  final String streamId;
  final String commentId;
  final String userId;
  final String userName;
  final String text;
  final DateTime timestamp;
  final String? userPhotoUrl;
}

class LiveCommentRemovedEvent extends ChatEvent {
  const LiveCommentRemovedEvent({
    required this.streamId,
    required this.commentId,
  });

  final String streamId;
  final String commentId;
}

class LiveReactionArrived extends ChatEvent {
  const LiveReactionArrived({
    required this.streamId,
    required this.userId,
    required this.reaction,
  });

  final String streamId;
  final String userId;
  final String reaction;
}

class LiveGiftArrived extends ChatEvent {
  const LiveGiftArrived({
    required this.streamId,
    required this.senderName,
    required this.giftName,
    this.quantity = 1,
  });

  final String streamId;
  final String senderName;
  final String giftName;
  final int quantity;
}

class LiveKicked extends ChatEvent {
  const LiveKicked({required this.streamId});

  final String streamId;
}

class LiveSocketError extends ChatEvent {
  const LiveSocketError({required this.message, this.streamId, this.code});

  final String message;
  final String? streamId;
  final String? code;
}
