import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../profile/domain/entities/user_profile.dart';
import '../domain/entities/message_request.dart';

class MessageRequestsStore {
  MessageRequestsStore(this._prefs);

  static const _key = 'chat.messageRequests.v1';

  final SharedPreferences _prefs;

  List<MessageRequest> readAll() {
    final raw = _prefs.getString(_key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [
        for (final item in decoded)
          if (item is Map)
            MessageRequest.fromJson(Map<String, dynamic>.from(item)),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> writeAll(List<MessageRequest> items) async {
    await _prefs.setString(
      _key,
      jsonEncode([for (final item in items) item.toJson()]),
    );
  }
}

class MessageRequestsNotifier extends AsyncNotifier<List<MessageRequest>> {
  @override
  Future<List<MessageRequest>> build() async {
    final prefs = await SharedPreferences.getInstance();
    return MessageRequestsStore(prefs).readAll();
  }

  Future<MessageRequestsStore> _store() async {
    final prefs = await SharedPreferences.getInstance();
    return MessageRequestsStore(prefs);
  }

  Future<MessageRequest> sendRequest({
    required UserProfile otherUser,
    required String preview,
  }) async {
    final current = state.value ?? await future;
    final existing = current
        .where(
          (item) =>
              item.otherUser.id == otherUser.id &&
              item.status == MessageRequestStatus.pending,
        )
        .firstOrNull;
    if (existing != null) return existing;

    final request = MessageRequest(
      id: 'req_${otherUser.id}_${DateTime.now().microsecondsSinceEpoch}',
      otherUser: otherUser,
      outgoing: true,
      preview: preview.trim().isEmpty ? 'Hi!' : preview.trim(),
      createdAt: DateTime.now().toUtc(),
    );
    final next = [request, ...current];
    state = AsyncData(next);
    await (await _store()).writeAll(next);
    return request;
  }

  Future<void> upsertIncomingFromLike(UserProfile otherUser) async {
    final current = state.value ?? await future;
    if (current.any((item) => item.otherUser.id == otherUser.id)) return;
    final request = MessageRequest(
      id: 'like_${otherUser.id}',
      otherUser: otherUser,
      outgoing: false,
      preview: 'Liked your profile',
      createdAt: DateTime.now().toUtc(),
    );
    final next = [request, ...current];
    state = AsyncData(next);
    await (await _store()).writeAll(next);
  }

  Future<void> accept(String requestId) async {
    final current = state.value ?? await future;
    final next = [
      for (final item in current)
        if (item.id == requestId)
          item.copyWith(status: MessageRequestStatus.accepted)
        else
          item,
    ];
    state = AsyncData(next);
    await (await _store()).writeAll(next);
  }

  Future<void> decline(String requestId) async {
    final current = state.value ?? await future;
    final next = [
      for (final item in current)
        if (item.id == requestId)
          item.copyWith(status: MessageRequestStatus.declined)
        else
          item,
    ];
    state = AsyncData(next);
    await (await _store()).writeAll(next);
  }
}

final messageRequestsProvider =
    AsyncNotifierProvider<MessageRequestsNotifier, List<MessageRequest>>(
      MessageRequestsNotifier.new,
    );
