import 'dart:async';

import 'package:clock/clock.dart';
import 'package:duolink/core/env.dart';
import 'package:duolink/core/failure.dart';
import 'package:duolink/core/logger.dart';
import 'package:duolink/core/result.dart';
import 'package:duolink/features/calls/domain/call_engine.dart';
import 'package:duolink/features/calls/domain/call_models.dart';
import 'package:meta/meta.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

@immutable
final class IncomingCallInvite {
  const IncomingCallInvite({
    required this.callId,
    required this.spaceId,
    required this.callerId,
    required this.callerName,
    required this.callType,
    required this.createdAtUtc,
  });

  final String callId;
  final String spaceId;
  final String callerId;
  final String callerName;
  final CallType callType;
  final DateTime createdAtUtc;
}

/// Manages durable `calls` rows, TURN credentials, push trigger, and private Realtime signaling.
abstract interface class CallSignalingRepository {
  Future<Result<List<IceServerConfig>, CallFailure>> fetchIceServers({
    required bool forceRelay,
  });

  Future<Result<String, CallFailure>> createOutgoingCall({
    required String spaceId,
    required String callerId,
    required String callerName,
    required String calleeId,
    required CallType callType,
  });

  Future<void> updateCallState({
    required String callId,
    required CallLifecycleState state,
    DateTime? connectedAtUtc,
    DateTime? endedAtUtc,
    String? endReason,
  });

  Stream<IncomingCallInvite> subscribeIncomingInvites({
    required String spaceId,
    required String currentUserId,
  });

  Stream<SignalPayload> joinCallChannel(String callId);

  Future<Result<void, CallFailure>> sendSignal({
    required String callId,
    required SignalPayload payload,
  });

  Future<void> leaveCallChannel();
}

/// Live Supabase PostgREST + private Broadcast `call:<id>` + Edge Function implementation.
final class SupabaseCallSignalingRepository implements CallSignalingRepository {
  SupabaseCallSignalingRepository({
    required this.env,
    required this.logger,
    SupabaseClient? client,
  }) : _explicitClient = client;

  final AppEnv env;
  final AppLogger logger;
  final SupabaseClient? _explicitClient;

  RealtimeChannel? _callChannel;
  StreamController<SignalPayload>? _signalController;
  RealtimeChannel? _spaceRingChannel;
  StreamController<IncomingCallInvite>? _ringController;

  SupabaseClient get _client => _explicitClient ?? Supabase.instance.client;

  static const _stunFallback = <IceServerConfig>[
    IceServerConfig(
      urls: <String>[
        'stun:stun.cloudflare.com:3478',
        'stun:stun.l.google.com:19302',
      ],
    ),
  ];

  Map<String, dynamic> _extractPayload(Map<String, dynamic> raw) {
    final nested = raw['payload'];
    if (nested is Map) {
      return Map<String, dynamic>.from(nested);
    }
    return raw;
  }

  @override
  Future<Result<List<IceServerConfig>, CallFailure>> fetchIceServers({
    required bool forceRelay,
  }) async {
    if (!env.isSupabaseConfigured) {
      if (forceRelay) {
        return const Err<List<IceServerConfig>, CallFailure>(
          CallTurnUnavailable(),
        );
      }
      return const Ok<List<IceServerConfig>, CallFailure>(_stunFallback);
    }

    try {
      final res = await _client.functions.invoke('turn-credentials');
      final data = Map<String, dynamic>.from(res.data as Map);
      final rawServers =
          (data['iceServers'] as List<dynamic>?) ?? const <dynamic>[];
      final parsed = <IceServerConfig>[];
      for (final item in rawServers) {
        if (item is Map) {
          final urlsRaw = item['urls'];
          final urls = urlsRaw is List
              ? urlsRaw.whereType<String>().toList(growable: false)
              : urlsRaw is String
              ? <String>[urlsRaw]
              : const <String>[];
          if (urls.isNotEmpty) {
            parsed.add(
              IceServerConfig(
                urls: urls,
                username: item['username'] as String?,
                credential: item['credential'] as String?,
              ),
            );
          }
        }
      }
      if (parsed.isEmpty) {
        if (forceRelay) {
          return const Err<List<IceServerConfig>, CallFailure>(
            CallTurnUnavailable(),
          );
        }
        return const Ok<List<IceServerConfig>, CallFailure>(_stunFallback);
      }
      logger.info('calls', 'turn.credentials_fetched', <String, Object?>{
        'server_count': parsed.length,
        'provider': data['provider'],
      });
      return Ok<List<IceServerConfig>, CallFailure>(parsed);
    } on Exception {
      logger.warn('calls', 'turn.fetch_failed', <String, Object?>{
        'force_relay': forceRelay,
      });
      if (forceRelay) {
        return const Err<List<IceServerConfig>, CallFailure>(
          CallTurnUnavailable(),
        );
      }
      return const Ok<List<IceServerConfig>, CallFailure>(_stunFallback);
    }
  }

  @override
  Future<Result<String, CallFailure>> createOutgoingCall({
    required String spaceId,
    required String callerId,
    required String callerName,
    required String calleeId,
    required CallType callType,
  }) async {
    if (!env.isSupabaseConfigured) {
      return const Err<String, CallFailure>(CallSignalingFailure());
    }
    try {
      final inserted = await _client
          .from('calls')
          .insert(<String, Object?>{
            'space_id': spaceId,
            'caller_id': callerId,
            'callee_id': calleeId,
            'call_type': callType.name,
            'state': 'ringing',
          })
          .select('id, started_at')
          .single();

      final callId = inserted['id'] as String;

      // Wake partner via high-priority FCM data push even if killed/backgrounded.
      unawaited(
        _client.functions
            .invoke(
              'notify-incoming-call',
              body: <String, Object?>{'call_id': callId},
            )
            .catchError((Object _) => const FunctionResponse(status: 500)),
      );

      // Broadcast foreground ring on private space channel for instant UI.
      final ringCh = _spaceRingChannel;
      if (ringCh != null) {
        unawaited(
          ringCh.sendBroadcastMessage(
            event: 'call:ring',
            payload: <String, dynamic>{
              'call_id': callId,
              'space_id': spaceId,
              'caller_id': callerId,
              'caller_name': callerName,
              'call_type': callType.name,
              'created_at': DateTime.now().toUtc().toIso8601String(),
            },
          ),
        );
      }

      logger.info('calls', 'call.created', <String, Object?>{
        'call_id': callId,
        'call_type': callType.name,
      });
      return Ok<String, CallFailure>(callId);
    } on Exception {
      return const Err<String, CallFailure>(CallSignalingFailure());
    }
  }

  String _dbStateName(CallLifecycleState s) => switch (s) {
    CallLifecycleState.outgoingRinging ||
    CallLifecycleState.incomingRinging => 'ringing',
    CallLifecycleState.connecting => 'connecting',
    CallLifecycleState.connected => 'connected',
    CallLifecycleState.reconnecting => 'reconnecting',
    CallLifecycleState.ended || CallLifecycleState.idle => 'ended',
    CallLifecycleState.declined => 'declined',
    CallLifecycleState.busy => 'busy',
    CallLifecycleState.noAnswer => 'no_answer',
    CallLifecycleState.failed => 'failed',
  };

  @override
  Future<void> updateCallState({
    required String callId,
    required CallLifecycleState state,
    DateTime? connectedAtUtc,
    DateTime? endedAtUtc,
    String? endReason,
  }) async {
    if (!env.isSupabaseConfigured) return;
    try {
      await _client
          .from('calls')
          .update(<String, Object?>{
            'state': _dbStateName(state),
            'connected_at': ?connectedAtUtc?.toUtc().toIso8601String(),
            'ended_at': ?endedAtUtc?.toUtc().toIso8601String(),
            'end_reason': ?endReason,
          })
          .eq('id', callId);
    } on Exception {
      logger.warn('calls', 'call.state_update_failed', <String, Object?>{
        'call_id': callId,
        'state': state.name,
      });
    }
  }

  @override
  Stream<IncomingCallInvite> subscribeIncomingInvites({
    required String spaceId,
    required String currentUserId,
  }) {
    unawaited(_spaceRingChannel?.let((ch) => _client.removeChannel(ch)));
    if (_ringController != null && !_ringController!.isClosed) {
      unawaited(_ringController!.close());
    }

    // ignore: close_sinks, Closed on re-subscribe or dispose.
    final ctrl = StreamController<IncomingCallInvite>.broadcast();
    _ringController = ctrl;

    if (!env.isSupabaseConfigured) return ctrl.stream;

    _spaceRingChannel =
        _client.channel(
            'space:$spaceId',
            opts: const RealtimeChannelConfig(private: true),
          )
          ..onBroadcast(
            event: 'call:ring',
            callback: (raw) {
              final map = _extractPayload(raw);
              final callerId = map['caller_id'];
              final callId = map['call_id'];
              if (callerId is String &&
                  callerId != currentUserId &&
                  callId is String) {
                ctrl.add(
                  IncomingCallInvite(
                    callId: callId,
                    spaceId: (map['space_id'] as String?) ?? spaceId,
                    callerId: callerId,
                    callerName: (map['caller_name'] as String?) ?? 'Partner',
                    callType: map['call_type'] == 'video'
                        ? CallType.video
                        : CallType.voice,
                    createdAtUtc: map['created_at'] is String
                        ? DateTime.parse(map['created_at'] as String).toUtc()
                        : DateTime.now().toUtc(),
                  ),
                );
              }
            },
          )
          ..subscribe();
    return ctrl.stream;
  }

  @override
  Stream<SignalPayload> joinCallChannel(String callId) {
    unawaited(leaveCallChannel());
    // ignore: close_sinks, Closed explicitly in leaveCallChannel().
    final ctrl = StreamController<SignalPayload>.broadcast();
    _signalController = ctrl;
    if (!env.isSupabaseConfigured) return ctrl.stream;

    _callChannel =
        _client.channel(
            'call:$callId',
            opts: const RealtimeChannelConfig(private: true),
          )
          ..onBroadcast(
            event: 'signal',
            callback: (raw) {
              final map = _extractPayload(raw);
              final signal = SignalPayload.tryFromJson(map);
              if (signal != null && !ctrl.isClosed) {
                ctrl.add(signal);
              }
            },
          )
          ..subscribe();
    return ctrl.stream;
  }

  @override
  Future<Result<void, CallFailure>> sendSignal({
    required String callId,
    required SignalPayload payload,
  }) async {
    final ch = _callChannel;
    if (!env.isSupabaseConfigured || ch == null) {
      return const Err<void, CallFailure>(CallSignalingFailure());
    }
    try {
      await ch.sendBroadcastMessage(
        event: 'signal',
        payload: payload.toJson(),
      );
      return const Ok<void, CallFailure>(null);
    } on Exception {
      return const Err<void, CallFailure>(CallSignalingFailure());
    }
  }

  @override
  Future<void> leaveCallChannel() async {
    final ch = _callChannel;
    _callChannel = null;
    if (ch != null) {
      await _client.removeChannel(ch);
    }
    final ctrl = _signalController;
    _signalController = null;
    if (ctrl != null && !ctrl.isClosed) {
      await ctrl.close();
    }
  }
}

extension<T> on T {
  R let<R>(R Function(T it) fn) => fn(this);
}

/// Deterministic in-memory call signaling double for unit & widget tests.
final class FakeCallSignalingRepository implements CallSignalingRepository {
  FakeCallSignalingRepository({
    Clock? clock,
    this.turnShouldFail = false,
  }) : _clock = clock ?? const Clock();

  final Clock _clock;
  bool turnShouldFail;
  final List<SignalPayload> sentSignals = <SignalPayload>[];
  final List<(String callId, CallLifecycleState state)> recordedStates =
      <(String, CallLifecycleState)>[];

  final _incomingInvites = StreamController<IncomingCallInvite>.broadcast();
  final _signals = StreamController<SignalPayload>.broadcast();
  int _nextCallSeq = 1;

  void emitIncomingInvite(IncomingCallInvite invite) {
    if (!_incomingInvites.isClosed) _incomingInvites.add(invite);
  }

  void emitRemoteSignal(SignalPayload payload) {
    if (!_signals.isClosed) _signals.add(payload);
  }

  @override
  Future<Result<List<IceServerConfig>, CallFailure>> fetchIceServers({
    required bool forceRelay,
  }) async {
    if (turnShouldFail && forceRelay) {
      return const Err<List<IceServerConfig>, CallFailure>(
        CallTurnUnavailable(),
      );
    }
    return const Ok<List<IceServerConfig>, CallFailure>(<IceServerConfig>[
      IceServerConfig(
        urls: <String>['turn:turn.example.com:3478?transport=udp'],
        username: 'u',
        credential: 'c',
      ),
    ]);
  }

  @override
  Future<Result<String, CallFailure>> createOutgoingCall({
    required String spaceId,
    required String callerId,
    required String callerName,
    required String calleeId,
    required CallType callType,
  }) async {
    final callId = 'call-${_nextCallSeq++}';
    recordedStates.add((callId, CallLifecycleState.outgoingRinging));
    return Ok<String, CallFailure>(callId);
  }

  @override
  Future<void> updateCallState({
    required String callId,
    required CallLifecycleState state,
    DateTime? connectedAtUtc,
    DateTime? endedAtUtc,
    String? endReason,
  }) async {
    recordedStates.add((callId, state));
  }

  @override
  Stream<IncomingCallInvite> subscribeIncomingInvites({
    required String spaceId,
    required String currentUserId,
  }) => _incomingInvites.stream;

  @override
  Stream<SignalPayload> joinCallChannel(String callId) => _signals.stream;

  @override
  Future<Result<void, CallFailure>> sendSignal({
    required String callId,
    required SignalPayload payload,
  }) async {
    sentSignals.add(payload);
    return const Ok<void, CallFailure>(null);
  }

  @override
  Future<void> leaveCallChannel() async {}

  Future<void> dispose() async {
    await _incomingInvites.close();
    await _signals.close();
  }

  DateTime nowUtc() => _clock.now().toUtc();
}
