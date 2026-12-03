import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/live_stream.dart';

class PendingLiveStart {
  const PendingLiveStart({
    required this.streamId,
    required this.stream,
    required this.credentials,
  });

  final String streamId;
  final LiveStreamCard stream;
  final LiveAgoraCredentials credentials;
}

class PendingLiveStartNotifier extends Notifier<PendingLiveStart?> {
  @override
  PendingLiveStart? build() => null;

  void set(PendingLiveStart value) => state = value;

  PendingLiveStart? take(String streamId) {
    final current = state;
    if (current == null || current.streamId != streamId) return null;
    state = null;
    return current;
  }

  void clear() => state = null;
}

final pendingLiveStartProvider =
    NotifierProvider<PendingLiveStartNotifier, PendingLiveStart?>(
      PendingLiveStartNotifier.new,
    );
