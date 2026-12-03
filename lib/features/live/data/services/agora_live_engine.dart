import 'dart:async';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../domain/entities/live_stream.dart';

/// Agora Live Broadcasting helper. Host = broadcaster, viewer = audience.
class AgoraLiveEngine {
  RtcEngine? _engine;
  final _remoteUids = <int>{};
  final _remoteController = StreamController<Set<int>>.broadcast();
  var _joined = false;
  VoidCallback? onTokenWillExpire;

  Stream<Set<int>> get remoteUids => _remoteController.stream;

  RtcEngine? get engine => _engine;

  bool get isJoined => _joined;

  Set<int> get currentRemoteUids => Set.unmodifiable(_remoteUids);

  Future<void> join({
    required LiveAgoraCredentials credentials,
    required bool asHost,
  }) async {
    if (!credentials.isJoinable) {
      _joined = true;
      return;
    }

    if (asHost) {
      final mic = await Permission.microphone.request();
      if (!mic.isGranted) {
        throw StateError('Microphone permission is required to go live.');
      }
      final cam = await Permission.camera.request();
      if (!cam.isGranted) {
        throw StateError('Camera permission is required to go live.');
      }
    }

    await leave();
    final engine = createAgoraRtcEngine();
    _engine = engine;
    await engine.initialize(
      RtcEngineContext(
        appId: credentials.appId,
        channelProfile: ChannelProfileType.channelProfileLiveBroadcasting,
      ),
    );
    engine.registerEventHandler(
      RtcEngineEventHandler(
        onJoinChannelSuccess: (connection, elapsed) {
          _joined = true;
        },
        onUserJoined: (connection, remoteUid, elapsed) {
          _remoteUids.add(remoteUid);
          _remoteController.add(Set.unmodifiable(_remoteUids));
        },
        onUserOffline: (connection, remoteUid, reason) {
          _remoteUids.remove(remoteUid);
          _remoteController.add(Set.unmodifiable(_remoteUids));
        },
        onTokenPrivilegeWillExpire: (connection, token) {
          onTokenWillExpire?.call();
        },
        onError: (err, msg) {
          debugPrint('Agora live error $err: $msg');
        },
      ),
    );

    await engine.enableAudio();
    await engine.enableVideo();
    if (asHost) {
      await engine.startPreview();
    }

    await engine.joinChannel(
      token: credentials.token,
      channelId: credentials.channelName,
      uid: credentials.uid,
      options: ChannelMediaOptions(
        clientRoleType: asHost
            ? ClientRoleType.clientRoleBroadcaster
            : ClientRoleType.clientRoleAudience,
        channelProfile: ChannelProfileType.channelProfileLiveBroadcasting,
        publishMicrophoneTrack: asHost,
        publishCameraTrack: asHost,
        autoSubscribeAudio: true,
        autoSubscribeVideo: true,
      ),
    );
  }

  Future<void> renewToken(String token) async {
    await _engine?.renewToken(token);
  }

  Future<void> setMuted(bool muted) async {
    await _engine?.muteLocalAudioStream(muted);
  }

  Future<void> leave() async {
    final engine = _engine;
    _engine = null;
    _joined = false;
    _remoteUids.clear();
    if (!_remoteController.isClosed) {
      _remoteController.add(const {});
    }
    if (engine == null) return;
    try {
      await engine.leaveChannel();
      await engine.release();
    } catch (error, stack) {
      debugPrint('Agora live leave failed: $error\n$stack');
    }
  }

  Future<void> dispose() async {
    await leave();
    await _remoteController.close();
  }
}
