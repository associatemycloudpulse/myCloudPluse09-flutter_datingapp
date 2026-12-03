import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/config/app_config.dart';
import '../../../../app/config/environment.dart';
import '../../../../core/di/repository_providers.dart';
import '../../../../core/realtime/chat_events.dart';
import '../../../../core/realtime/chat_socket.dart';
import '../../domain/entities/live_stream.dart';

class LiveFeedViewModel extends AsyncNotifier<List<LiveStreamCard>> {
  StreamSubscription<ChatEvent>? _socketSub;
  Timer? _demoPulse;
  var _subscribed = false;

  @override
  Future<List<LiveStreamCard>> build() async {
    ref.onDispose(() {
      _socketSub?.cancel();
      _demoPulse?.cancel();
      if (_subscribed) {
        ref.read(chatSocketProvider).liveUnsubscribe();
        _subscribed = false;
      }
    });

    final config = ref.watch(appConfigProvider);
    if (!config.usesMockFor(DataFeature.live)) {
      _listenSocket();
      ref.read(chatSocketProvider).liveSubscribe();
      _subscribed = true;
    }

    final streams = await ref.read(liveRepositoryProvider).listStreams();
    if (config.usesMockFor(DataFeature.live)) {
      _startDemoViewerPulse();
    }
    return streams;
  }

  void _startDemoViewerPulse() {
    _demoPulse?.cancel();
    _demoPulse = Timer.periodic(const Duration(seconds: 4), (_) {
      final current = state.value;
      if (current == null || current.isEmpty) return;
      state = AsyncData([
        for (var i = 0; i < current.length; i++)
          current[i].copyWith(
            viewerCount: current[i].viewerCount + 1 + (i % 3),
          ),
      ]);
    });
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(liveRepositoryProvider).listStreams(),
    );
  }

  void _listenSocket() {
    _socketSub?.cancel();
    _socketSub = ref.read(chatSocketProvider).events.listen((event) {
      switch (event) {
        case SocketConnected():
          ref.read(chatSocketProvider).liveSubscribe();
          _subscribed = true;
          unawaited(refresh());
        case LiveStarted(
          :final streamId,
          :final title,
          :final hostId,
          :final hostName,
        ):
          final current = state.value;
          if (current != null && !current.any((s) => s.id == streamId)) {
            state = AsyncData([
              LiveStreamCard(
                id: streamId,
                hostId: hostId ?? '',
                hostName: hostName ?? 'Host',
                title: title,
                viewerCount: 0,
                category: 'Live',
              ),
              ...current,
            ]);
          }
          unawaited(refresh());
        case LiveEndedEvent(:final streamId):
          final current = state.value;
          if (current != null) {
            state = AsyncData([
              for (final item in current)
                if (item.id != streamId) item,
            ]);
          }
          unawaited(refresh());
        default:
          break;
      }
    });
  }
}

final liveFeedViewModelProvider =
    AsyncNotifierProvider.autoDispose<LiveFeedViewModel, List<LiveStreamCard>>(
      LiveFeedViewModel.new,
    );

/// True when the Live tab should show the demo banner (mock / hybrid mock).
final liveIsDemoModeProvider = Provider<bool>((ref) {
  return ref.watch(appConfigProvider).usesMockFor(DataFeature.live);
});
