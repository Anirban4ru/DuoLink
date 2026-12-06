import 'dart:async';

import 'package:clock/clock.dart';
import 'package:duolink/core/env.dart';
import 'package:duolink/core/failure.dart';
import 'package:duolink/core/logger.dart';
import 'package:duolink/core/result.dart';
import 'package:duolink/data/security/credential_store.dart';
import 'package:duolink/features/pairing/domain/pairing_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Result of creating a space or redeeming a partner invite.
final class SpaceOnboardingResult {
  const SpaceOnboardingResult({
    required this.spaceId,
    required this.userId,
    required this.role,
    required this.displayName,
    required this.recoveryCode,
  });

  final String spaceId;
  final String userId;
  final SpaceRole role;
  final String displayName;
  final String recoveryCode;
}

/// Coordinates auth, private space creation, invites, devices, and wipe flows.
abstract interface class PairingRepository {
  bool get isConfigured;

  Future<Result<String?, PairingFailure>> currentAuthenticatedUserId();

  Future<Result<String, PairingFailure>> signInWithPassword({
    required String email,
    required String password,
  });

  Future<Result<SpaceOnboardingResult, PairingFailure>> createSpace({
    required String displayName,
    required String spaceName,
  });

  Future<Result<ActiveInvite, PairingFailure>> createInvite();

  Future<Result<void, PairingFailure>> revokeActiveInvites(String spaceId);

  Future<Result<SpaceOnboardingResult, PairingFailure>> redeemInvite({
    required String inviteCode,
    required String email,
    required String password,
    required String displayName,
  });

  Future<Result<SpaceInfo?, PairingFailure>> fetchActiveSpace();

  Future<Result<List<DeviceSessionInfo>, PairingFailure>> listDeviceSessions(
    String spaceId,
  );

  Future<Result<void, PairingFailure>> revokeDeviceToken(String deviceTokenId);

  Future<Result<void, PairingFailure>> revokeAllOtherSessions(
    String targetUserId,
  );

  Future<Result<void, PairingFailure>> deleteRemoteData({
    required String mode,
  });

  Future<Result<void, PairingFailure>> signOut();
}

/// Live Supabase implementation using PostgREST, Auth, and Edge Functions.
final class SupabasePairingRepository implements PairingRepository {
  SupabasePairingRepository({
    required this.env,
    required this.credentialStore,
    required this.logger,
    SupabaseClient? client,
  }) : _explicitClient = client;

  final AppEnv env;
  final CredentialStore credentialStore;
  final AppLogger logger;
  final SupabaseClient? _explicitClient;

  @override
  bool get isConfigured => env.isSupabaseConfigured;

  SupabaseClient get _client => _explicitClient ?? Supabase.instance.client;

  PairingFailure _mapFunctionError(FunctionException e) {
    final details = e.details;
    String? code;
    if (details is Map) {
      code = details['error']?.toString();
    }
    code ??= e.status == 429
        ? 'too_many_attempts'
        : 'function_error_${e.status}';
    return switch (code) {
      'expired' => const InviteExpired(),
      'already_used' => const InviteAlreadyUsed(),
      'too_many_attempts' => const InviteTooManyAttempts(),
      'space_full' => const SpaceAlreadyFull(),
      'invalid_code' => const InviteInvalid(),
      _ => PairingOperationFailed(code),
    };
  }

  @override
  Future<Result<String?, PairingFailure>> currentAuthenticatedUserId() async {
    if (!isConfigured) return const Ok<String?, PairingFailure>(null);
    return Ok<String?, PairingFailure>(_client.auth.currentUser?.id);
  }

  @override
  Future<Result<String, PairingFailure>> signInWithPassword({
    required String email,
    required String password,
  }) async {
    if (!isConfigured) {
      return const Err<String, PairingFailure>(
        PairingOperationFailed('not_configured'),
      );
    }
    try {
      final res = await _client.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      final user = res.user;
      if (user == null) {
        return const Err<String, PairingFailure>(
          PairingOperationFailed('auth_failed'),
        );
      }
      await credentialStore.saveAuthEmail(email.trim().toLowerCase());
      logger.info('pairing', 'auth.signed_in', <String, Object?>{
        'user_id': user.id,
      });
      return Ok<String, PairingFailure>(user.id);
    } on AuthException {
      return const Err<String, PairingFailure>(
        PairingOperationFailed('auth_error'),
      );
    } on Exception {
      return const Err<String, PairingFailure>(
        PairingOperationFailed('network_error'),
      );
    }
  }

  @override
  Future<Result<SpaceOnboardingResult, PairingFailure>> createSpace({
    required String displayName,
    required String spaceName,
  }) async {
    if (!isConfigured) {
      return const Err<SpaceOnboardingResult, PairingFailure>(
        PairingOperationFailed('not_configured'),
      );
    }
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      return const Err<SpaceOnboardingResult, PairingFailure>(
        PairingOperationFailed('unauthenticated'),
      );
    }
    try {
      final response = await _client.functions.invoke(
        'create-space',
        body: <String, Object?>{
          'display_name': displayName.trim(),
          'space_name': spaceName.trim(),
        },
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      final spaceId = data['space_id'] as String;
      final recoveryCode = data['recovery_code'] as String;

      await credentialStore.saveSpaceBinding(
        spaceId: spaceId,
        userId: userId,
        role: SpaceRole.owner.name,
        myName: displayName.trim(),
      );
      await credentialStore.savePendingRecoveryCode(recoveryCode);
      logger.info('pairing', 'space.created', <String, Object?>{
        'space_id': spaceId,
      });
      return Ok<SpaceOnboardingResult, PairingFailure>(
        SpaceOnboardingResult(
          spaceId: spaceId,
          userId: userId,
          role: SpaceRole.owner,
          displayName: displayName.trim(),
          recoveryCode: recoveryCode,
        ),
      );
    } on FunctionException catch (e) {
      return Err<SpaceOnboardingResult, PairingFailure>(_mapFunctionError(e));
    } on Exception {
      return const Err<SpaceOnboardingResult, PairingFailure>(
        PairingOperationFailed('create_space_error'),
      );
    }
  }

  @override
  Future<Result<ActiveInvite, PairingFailure>> createInvite() async {
    if (!isConfigured) {
      return const Err<ActiveInvite, PairingFailure>(
        PairingOperationFailed('not_configured'),
      );
    }
    try {
      final response = await _client.functions.invoke('create-invite');
      final data = Map<String, dynamic>.from(response.data as Map);
      final invite = ActiveInvite(
        inviteId: data['invite_id'] as String,
        code: data['code'] as String,
        expiresAtUtc: DateTime.parse(data['expires_at'] as String).toUtc(),
      );
      logger.info('pairing', 'invite.created', <String, Object?>{
        'invite_id': invite.inviteId,
      });
      return Ok<ActiveInvite, PairingFailure>(invite);
    } on FunctionException catch (e) {
      return Err<ActiveInvite, PairingFailure>(_mapFunctionError(e));
    } on Exception {
      return const Err<ActiveInvite, PairingFailure>(
        PairingOperationFailed('create_invite_error'),
      );
    }
  }

  @override
  Future<Result<void, PairingFailure>> revokeActiveInvites(
    String spaceId,
  ) async {
    if (!isConfigured) {
      return const Err<void, PairingFailure>(
        PairingOperationFailed('not_configured'),
      );
    }
    try {
      await _client
          .from('invite_codes')
          .update(<String, Object?>{
            'revoked_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('space_id', spaceId)
          .isFilter('redeemed_at', null)
          .isFilter('revoked_at', null);
      logger.info('pairing', 'invite.revoked', <String, Object?>{
        'space_id': spaceId,
      });
      return const Ok<void, PairingFailure>(null);
    } on Exception {
      return const Err<void, PairingFailure>(
        PairingOperationFailed('revoke_invite_error'),
      );
    }
  }

  @override
  Future<Result<SpaceOnboardingResult, PairingFailure>> redeemInvite({
    required String inviteCode,
    required String email,
    required String password,
    required String displayName,
  }) async {
    if (!isConfigured) {
      return const Err<SpaceOnboardingResult, PairingFailure>(
        PairingOperationFailed('not_configured'),
      );
    }
    try {
      final response = await _client.functions.invoke(
        'redeem-invite',
        body: <String, Object?>{
          'invite_code': inviteCode.trim(),
          'email': email.trim().toLowerCase(),
          'password': password,
          'display_name': displayName.trim(),
        },
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      final spaceId = data['space_id'] as String;
      final userId = data['user_id'] as String;
      final recoveryCode = data['recovery_code'] as String;

      final signInRes = await _client.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      if (signInRes.user == null) {
        return const Err<SpaceOnboardingResult, PairingFailure>(
          PairingOperationFailed('signin_after_redeem_failed'),
        );
      }

      await credentialStore.saveAuthEmail(email.trim().toLowerCase());
      await credentialStore.saveSpaceBinding(
        spaceId: spaceId,
        userId: userId,
        role: SpaceRole.partner.name,
        myName: displayName.trim(),
      );
      await credentialStore.savePendingRecoveryCode(recoveryCode);
      logger.info('pairing', 'invite.redeemed', <String, Object?>{
        'space_id': spaceId,
      });

      return Ok<SpaceOnboardingResult, PairingFailure>(
        SpaceOnboardingResult(
          spaceId: spaceId,
          userId: userId,
          role: SpaceRole.partner,
          displayName: displayName.trim(),
          recoveryCode: recoveryCode,
        ),
      );
    } on FunctionException catch (e) {
      return Err<SpaceOnboardingResult, PairingFailure>(_mapFunctionError(e));
    } on Exception {
      return const Err<SpaceOnboardingResult, PairingFailure>(
        PairingOperationFailed('redeem_error'),
      );
    }
  }

  @override
  Future<Result<SpaceInfo?, PairingFailure>> fetchActiveSpace() async {
    if (!isConfigured) {
      final spaceId = await credentialStore.readSpaceId();
      final userId = await credentialStore.readUserId();
      if (spaceId == null || userId == null) {
        return const Ok<SpaceInfo?, PairingFailure>(null);
      }
      final roleRaw = await credentialStore.readRole();
      final myName = await credentialStore.readMyName() ?? 'You';
      final partnerId = await credentialStore.readPartnerUserId();
      final partnerName = await credentialStore.readPartnerName();
      return Ok<SpaceInfo?, PairingFailure>(
        SpaceInfo(
          id: spaceId,
          name: 'Private Space',
          members: <SpaceMember>[
            SpaceMember(
              id: 'local-$userId',
              spaceId: spaceId,
              userId: userId,
              role: roleRaw == 'partner' ? SpaceRole.partner : SpaceRole.owner,
              displayName: myName,
              joinedAtUtc: DateTime.now().toUtc(),
            ),
            if (partnerId != null)
              SpaceMember(
                id: 'local-$partnerId',
                spaceId: spaceId,
                userId: partnerId,
                role: roleRaw == 'partner'
                    ? SpaceRole.owner
                    : SpaceRole.partner,
                displayName: partnerName ?? 'Partner',
                joinedAtUtc: DateTime.now().toUtc(),
              ),
          ],
        ),
      );
    }

    final userId = _client.auth.currentUser?.id;
    if (userId == null) return const Ok<SpaceInfo?, PairingFailure>(null);

    try {
      final rows = await _client
          .from('spaces')
          .select(
            'id, name, retention_days, space_members(id, space_id, user_id, role, display_name, joined_at, revoked_at)',
          )
          .limit(1);

      if (rows.isEmpty) {
        return const Ok<SpaceInfo?, PairingFailure>(null);
      }

      final row = rows.first;
      final rawMembers =
          (row['space_members'] as List<dynamic>?) ?? const <dynamic>[];
      final members = rawMembers
          .map((m) {
            final map = Map<String, dynamic>.from(m as Map);
            return SpaceMember(
              id: map['id'] as String,
              spaceId: map['space_id'] as String,
              userId: map['user_id'] as String,
              role: map['role'] == 'partner'
                  ? SpaceRole.partner
                  : SpaceRole.owner,
              displayName: map['display_name'] as String,
              joinedAtUtc: DateTime.parse(map['joined_at'] as String).toUtc(),
              revokedAtUtc: map['revoked_at'] == null
                  ? null
                  : DateTime.parse(map['revoked_at'] as String).toUtc(),
            );
          })
          .toList(growable: false);

      final info = SpaceInfo(
        id: row['id'] as String,
        name: row['name'] as String,
        retentionDays: (row['retention_days'] as num?)?.toInt(),
        members: members,
      );

      final me = members.where((m) => m.userId == userId).firstOrNull;
      final partner = info.partnerOf(userId);
      if (me != null) {
        await credentialStore.saveSpaceBinding(
          spaceId: info.id,
          userId: userId,
          role: me.role.name,
          myName: me.displayName,
          partnerUserId: partner?.userId,
          partnerName: partner?.displayName,
        );
      }
      return Ok<SpaceInfo?, PairingFailure>(info);
    } on Exception {
      return const Err<SpaceInfo?, PairingFailure>(
        PairingOperationFailed('fetch_space_error'),
      );
    }
  }

  @override
  Future<Result<List<DeviceSessionInfo>, PairingFailure>> listDeviceSessions(
    String spaceId,
  ) async {
    if (!isConfigured) {
      return const Ok<List<DeviceSessionInfo>, PairingFailure>(
        <DeviceSessionInfo>[],
      );
    }
    try {
      final rows = await _client
          .from('device_tokens')
          .select(
            'id, user_id, device_id, device_label, platform, updated_at, revoked_at',
          )
          .eq('space_id', spaceId)
          .order('updated_at', ascending: false);

      final list = rows
          .map((map) {
            return DeviceSessionInfo(
              id: map['id'] as String,
              userId: map['user_id'] as String,
              deviceId: map['device_id'] as String,
              deviceLabel: (map['device_label'] as String?) ?? 'Android Device',
              platform: (map['platform'] as String?) ?? 'android',
              updatedAtUtc: DateTime.parse(map['updated_at'] as String).toUtc(),
              revokedAtUtc: map['revoked_at'] == null
                  ? null
                  : DateTime.parse(map['revoked_at'] as String).toUtc(),
            );
          })
          .toList(growable: false);
      return Ok<List<DeviceSessionInfo>, PairingFailure>(list);
    } on Exception {
      return const Err<List<DeviceSessionInfo>, PairingFailure>(
        PairingOperationFailed('list_devices_error'),
      );
    }
  }

  @override
  Future<Result<void, PairingFailure>> revokeDeviceToken(
    String deviceTokenId,
  ) async {
    if (!isConfigured) {
      return const Err<void, PairingFailure>(
        PairingOperationFailed('not_configured'),
      );
    }
    try {
      await _client.functions.invoke(
        'revoke-sessions',
        body: <String, Object?>{'device_token_id': deviceTokenId},
      );
      return const Ok<void, PairingFailure>(null);
    } on FunctionException catch (e) {
      return Err<void, PairingFailure>(_mapFunctionError(e));
    } on Exception {
      return const Err<void, PairingFailure>(
        PairingOperationFailed('revoke_token_error'),
      );
    }
  }

  @override
  Future<Result<void, PairingFailure>> revokeAllOtherSessions(
    String targetUserId,
  ) async {
    if (!isConfigured) {
      return const Err<void, PairingFailure>(
        PairingOperationFailed('not_configured'),
      );
    }
    try {
      await _client.functions.invoke(
        'revoke-sessions',
        body: <String, Object?>{'target_user_id': targetUserId},
      );
      return const Ok<void, PairingFailure>(null);
    } on FunctionException catch (e) {
      return Err<void, PairingFailure>(_mapFunctionError(e));
    } on Exception {
      return const Err<void, PairingFailure>(
        PairingOperationFailed('revoke_session_error'),
      );
    }
  }

  @override
  Future<Result<void, PairingFailure>> deleteRemoteData({
    required String mode,
  }) async {
    if (!isConfigured) return const Ok<void, PairingFailure>(null);
    try {
      await _client.functions.invoke(
        'delete-space-data',
        body: <String, Object?>{'mode': mode},
      );
      return const Ok<void, PairingFailure>(null);
    } on FunctionException catch (e) {
      return Err<void, PairingFailure>(_mapFunctionError(e));
    } on Exception {
      return const Err<void, PairingFailure>(
        PairingOperationFailed('delete_data_error'),
      );
    }
  }

  @override
  Future<Result<void, PairingFailure>> signOut() async {
    if (isConfigured) {
      await _client.auth.signOut();
    }
    await credentialStore.clearSpaceBinding();
    return const Ok<void, PairingFailure>(null);
  }
}

/// Deterministic in-memory test implementation covering M2 state & error flows.
final class FakePairingRepository implements PairingRepository {
  FakePairingRepository({
    Clock? clock,
    this.configured = true,
    this.initialUserId,
    this.initialSpace,
    this.nextRedeemFailure,
  }) : _clock = clock ?? const Clock(),
       _currentUserId = initialUserId,
       _space = initialSpace;

  final Clock _clock;
  bool configured;
  String? _currentUserId;
  SpaceInfo? _space;
  ActiveInvite? _activeInvite;
  PairingFailure? nextRedeemFailure;
  final List<DeviceSessionInfo> devices = <DeviceSessionInfo>[];

  final String? initialUserId;
  final SpaceInfo? initialSpace;

  @override
  bool get isConfigured => configured;

  @override
  Future<Result<String?, PairingFailure>> currentAuthenticatedUserId() async =>
      Ok<String?, PairingFailure>(_currentUserId);

  @override
  Future<Result<String, PairingFailure>> signInWithPassword({
    required String email,
    required String password,
  }) async {
    if (email.isEmpty || password.length < 6) {
      return const Err<String, PairingFailure>(
        PairingOperationFailed('auth_error'),
      );
    }
    _currentUserId ??= 'user-owner';
    return Ok<String, PairingFailure>(_currentUserId!);
  }

  @override
  Future<Result<SpaceOnboardingResult, PairingFailure>> createSpace({
    required String displayName,
    required String spaceName,
  }) async {
    final userId = _currentUserId ?? 'user-owner';
    _currentUserId = userId;
    const spaceId = 'space-1';
    _space = SpaceInfo(
      id: spaceId,
      name: spaceName.trim().isEmpty ? 'Our Space' : spaceName.trim(),
      members: <SpaceMember>[
        SpaceMember(
          id: 'mem-1',
          spaceId: spaceId,
          userId: userId,
          role: SpaceRole.owner,
          displayName: displayName.trim(),
          joinedAtUtc: _clock.now().toUtc(),
        ),
      ],
    );
    return Ok<SpaceOnboardingResult, PairingFailure>(
      SpaceOnboardingResult(
        spaceId: spaceId,
        userId: userId,
        role: SpaceRole.owner,
        displayName: displayName.trim(),
        recoveryCode: 'ABCD-2345-EFGH-6789',
      ),
    );
  }

  @override
  Future<Result<ActiveInvite, PairingFailure>> createInvite() async {
    final invite = ActiveInvite(
      inviteId: 'inv-${_clock.now().millisecondsSinceEpoch}',
      code: '2345-ABCD',
      expiresAtUtc: _clock.now().toUtc().add(const Duration(minutes: 15)),
    );
    _activeInvite = invite;
    return Ok<ActiveInvite, PairingFailure>(invite);
  }

  @override
  Future<Result<void, PairingFailure>> revokeActiveInvites(
    String spaceId,
  ) async {
    _activeInvite = null;
    return const Ok<void, PairingFailure>(null);
  }

  @override
  Future<Result<SpaceOnboardingResult, PairingFailure>> redeemInvite({
    required String inviteCode,
    required String email,
    required String password,
    required String displayName,
  }) async {
    if (nextRedeemFailure != null) {
      return Err<SpaceOnboardingResult, PairingFailure>(nextRedeemFailure!);
    }
    if (inviteCode.replaceAll('-', '').trim().length < 8) {
      return const Err<SpaceOnboardingResult, PairingFailure>(InviteInvalid());
    }
    _currentUserId = 'user-partner';
    const spaceId = 'space-1';
    _space = SpaceInfo(
      id: spaceId,
      name: 'Our Space',
      members: <SpaceMember>[
        SpaceMember(
          id: 'mem-1',
          spaceId: spaceId,
          userId: 'user-owner',
          role: SpaceRole.owner,
          displayName: 'Alex',
          joinedAtUtc: _clock.now().toUtc(),
        ),
        SpaceMember(
          id: 'mem-2',
          spaceId: spaceId,
          userId: 'user-partner',
          role: SpaceRole.partner,
          displayName: displayName.trim(),
          joinedAtUtc: _clock.now().toUtc(),
        ),
      ],
    );
    _activeInvite = null;
    return Ok<SpaceOnboardingResult, PairingFailure>(
      SpaceOnboardingResult(
        spaceId: spaceId,
        userId: 'user-partner',
        role: SpaceRole.partner,
        displayName: displayName.trim(),
        recoveryCode: 'WXYZ-8923-JKLM-4567',
      ),
    );
  }

  @override
  Future<Result<SpaceInfo?, PairingFailure>> fetchActiveSpace() async =>
      Ok<SpaceInfo?, PairingFailure>(_space);

  @override
  Future<Result<List<DeviceSessionInfo>, PairingFailure>> listDeviceSessions(
    String spaceId,
  ) async => Ok<List<DeviceSessionInfo>, PairingFailure>(
    List<DeviceSessionInfo>.unmodifiable(devices),
  );

  @override
  Future<Result<void, PairingFailure>> revokeDeviceToken(
    String deviceTokenId,
  ) async {
    for (var i = 0; i < devices.length; i++) {
      if (devices[i].id == deviceTokenId) {
        final d = devices[i];
        devices[i] = DeviceSessionInfo(
          id: d.id,
          userId: d.userId,
          deviceId: d.deviceId,
          deviceLabel: d.deviceLabel,
          platform: d.platform,
          updatedAtUtc: d.updatedAtUtc,
          revokedAtUtc: _clock.now().toUtc(),
        );
      }
    }
    return const Ok<void, PairingFailure>(null);
  }

  @override
  Future<Result<void, PairingFailure>> revokeAllOtherSessions(
    String targetUserId,
  ) async {
    for (var i = 0; i < devices.length; i++) {
      if (devices[i].userId == targetUserId) {
        final d = devices[i];
        devices[i] = DeviceSessionInfo(
          id: d.id,
          userId: d.userId,
          deviceId: d.deviceId,
          deviceLabel: d.deviceLabel,
          platform: d.platform,
          updatedAtUtc: d.updatedAtUtc,
          revokedAtUtc: _clock.now().toUtc(),
        );
      }
    }
    return const Ok<void, PairingFailure>(null);
  }

  @override
  Future<Result<void, PairingFailure>> deleteRemoteData({
    required String mode,
  }) async => const Ok<void, PairingFailure>(null);

  @override
  Future<Result<void, PairingFailure>> signOut() async {
    _currentUserId = null;
    _space = null;
    return const Ok<void, PairingFailure>(null);
  }

  ActiveInvite? get currentInvite => _activeInvite;
}
