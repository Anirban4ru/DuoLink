import 'dart:async';

import 'package:duolink/core/app_state_providers.dart';
import 'package:duolink/core/failure.dart';
import 'package:duolink/core/providers.dart';
import 'package:duolink/core/result.dart';
import 'package:duolink/features/pairing/data/pairing_repository.dart';
import 'package:duolink/features/pairing/domain/pairing_models.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum PairingStep {
  loading,
  unconfigured,
  needsAuthOrRedeem,
  needsCreateSpace,
  needsRecoveryAck,
  waitingForPartner,
  paired,
}

@immutable
final class PairingState {
  const PairingState({
    required this.step,
    this.isBusy = false,
    this.userId,
    this.space,
    this.activeInvite,
    this.pendingRecoveryCode,
    this.errorMessage,
  });

  final PairingStep step;
  final bool isBusy;
  final String? userId;
  final SpaceInfo? space;
  final ActiveInvite? activeInvite;
  final String? pendingRecoveryCode;
  final String? errorMessage;

  SpaceMember? get partner {
    final s = space;
    final uid = userId;
    if (s == null || uid == null) return null;
    return s.partnerOf(uid);
  }

  String get partnerDisplayName => partner?.displayName ?? 'Partner';

  PairingState copyWith({
    PairingStep? step,
    bool? isBusy,
    String? userId,
    bool clearUserId = false,
    SpaceInfo? space,
    bool clearSpace = false,
    ActiveInvite? activeInvite,
    bool clearInvite = false,
    String? pendingRecoveryCode,
    bool clearRecovery = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PairingState(
      step: step ?? this.step,
      isBusy: isBusy ?? this.isBusy,
      userId: clearUserId ? null : (userId ?? this.userId),
      space: clearSpace ? null : (space ?? this.space),
      activeInvite: clearInvite ? null : (activeInvite ?? this.activeInvite),
      pendingRecoveryCode: clearRecovery
          ? null
          : (pendingRecoveryCode ?? this.pendingRecoveryCode),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final pairingRepositoryProvider = Provider<PairingRepository>((ref) {
  return SupabasePairingRepository(
    env: ref.watch(appEnvProvider),
    credentialStore: ref.watch(credentialStoreProvider),
    logger: ref.watch(appLoggerProvider),
  );
});

final pairingControllerProvider =
    NotifierProvider<PairingController, PairingState>(PairingController.new);

/// Orchestrates space creation, invite lifecycle, recovery code ack, and partner state.
class PairingController extends Notifier<PairingState> {
  @override
  PairingState build() => const PairingState(step: PairingStep.loading);

  PairingRepository get _repo => ref.read(pairingRepositoryProvider);

  String _describeFailure(PairingFailure failure) => switch (failure) {
    InviteExpired() =>
      'Invite code has expired. Ask your partner for a new code.',
    InviteAlreadyUsed() => 'This invite code has already been redeemed.',
    InviteTooManyAttempts() =>
      'Too many invalid attempts. Request a fresh invite code.',
    SpaceAlreadyFull() => 'This private space already has two active members.',
    InviteInvalid() => 'Invite code format or value is invalid.',
    PairingOperationFailed(:final reasonCode) => switch (reasonCode) {
      'auth_error' => 'Incorrect email or password.',
      'already_in_space' => 'Your account already belongs to a private space.',
      'space_exists' =>
        'A private space already exists on this server. Join using an invite.',
      'unauthenticated' => 'Please sign in first.',
      'not_configured' => 'Supabase backend is not configured.',
      'account_creation_failed' =>
        'Could not create partner account (email may already exist).',
      _ => 'Request failed ($reasonCode). Please check connection and retry.',
    },
  };

  Future<void> initialize() async {
    state = state.copyWith(step: PairingStep.loading, clearError: true);
    final creds = ref.read(credentialStoreProvider);
    await creds.getOrCreateDeviceId();

    final pendingCode = await creds.readPendingRecoveryCode();
    final acked = await creds.isRecoveryAcknowledged();

    if (!_repo.isConfigured) {
      final localSpaceRes = await _repo.fetchActiveSpace();
      final localSpace = switch (localSpaceRes) {
        Ok(:final value) => value,
        Err() => null,
      };
      if (localSpace != null) {
        final uid = await creds.readUserId();
        state = PairingState(
          step: (pendingCode != null && !acked)
              ? PairingStep.needsRecoveryAck
              : (localSpace.isPaired
                    ? PairingStep.paired
                    : PairingStep.waitingForPartner),
          userId: uid,
          space: localSpace,
          pendingRecoveryCode: pendingCode,
        );
        return;
      }
      state = const PairingState(step: PairingStep.unconfigured);
      return;
    }

    final userRes = await _repo.currentAuthenticatedUserId();
    final uid = switch (userRes) {
      Ok(:final value) => value,
      Err(:final failure) => () {
        state = state.copyWith(
          step: PairingStep.needsAuthOrRedeem,
          errorMessage: _describeFailure(failure),
        );
        return null;
      }(),
    };
    if (uid == null) {
      state = const PairingState(step: PairingStep.needsAuthOrRedeem);
      return;
    }

    final spaceRes = await _repo.fetchActiveSpace();
    switch (spaceRes) {
      case Err(:final failure):
        state = PairingState(
          step: PairingStep.needsAuthOrRedeem,
          userId: uid,
          errorMessage: _describeFailure(failure),
        );
      case Ok(:final value):
        if (value == null) {
          state = PairingState(
            step: PairingStep.needsCreateSpace,
            userId: uid,
          );
          return;
        }
        if (pendingCode != null && !acked) {
          state = PairingState(
            step: PairingStep.needsRecoveryAck,
            userId: uid,
            space: value,
            pendingRecoveryCode: pendingCode,
          );
          return;
        }
        state = PairingState(
          step: value.isPaired
              ? PairingStep.paired
              : PairingStep.waitingForPartner,
          userId: uid,
          space: value,
        );
    }
  }

  Future<bool> signInOwner({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isBusy: true, clearError: true);
    final res = await _repo.signInWithPassword(
      email: email,
      password: password,
    );
    switch (res) {
      case Err(:final failure):
        state = state.copyWith(
          isBusy: false,
          errorMessage: _describeFailure(failure),
        );
        return false;
      case Ok(:final value):
        state = state.copyWith(userId: value, isBusy: false);
        await initialize();
        return true;
    }
  }

  Future<bool> createSpace({
    required String displayName,
    required String spaceName,
  }) async {
    state = state.copyWith(isBusy: true, clearError: true);
    final res = await _repo.createSpace(
      displayName: displayName,
      spaceName: spaceName,
    );
    switch (res) {
      case Err(:final failure):
        state = state.copyWith(
          isBusy: false,
          errorMessage: _describeFailure(failure),
        );
        return false;
      case Ok(:final value):
        final spaceRes = await _repo.fetchActiveSpace();
        final space = switch (spaceRes) {
          Ok(value: final fetched) => fetched,
          Err() => null,
        };
        state = PairingState(
          step: PairingStep.needsRecoveryAck,
          userId: value.userId,
          space: space,
          pendingRecoveryCode: value.recoveryCode,
        );
        return true;
    }
  }

  Future<bool> redeemInvite({
    required String inviteCode,
    required String email,
    required String password,
    required String displayName,
  }) async {
    state = state.copyWith(isBusy: true, clearError: true);
    final res = await _repo.redeemInvite(
      inviteCode: inviteCode,
      email: email,
      password: password,
      displayName: displayName,
    );
    switch (res) {
      case Err(:final failure):
        state = state.copyWith(
          isBusy: false,
          errorMessage: _describeFailure(failure),
        );
        return false;
      case Ok(:final value):
        final spaceRes = await _repo.fetchActiveSpace();
        final space = switch (spaceRes) {
          Ok(value: final fetched) => fetched,
          Err() => null,
        };
        state = PairingState(
          step: PairingStep.needsRecoveryAck,
          userId: value.userId,
          space: space,
          pendingRecoveryCode: value.recoveryCode,
        );
        return true;
    }
  }

  Future<void> acknowledgeRecoveryCode() async {
    state = state.copyWith(isBusy: true, clearError: true);
    await ref.read(credentialStoreProvider).acknowledgeRecoveryCode();
    final spaceRes = await _repo.fetchActiveSpace();
    final space = switch (spaceRes) {
      Ok(:final value) => value,
      Err() => state.space,
    };
    state = state.copyWith(
      isBusy: false,
      clearRecovery: true,
      space: space,
      step: (space?.isPaired ?? false)
          ? PairingStep.paired
          : PairingStep.waitingForPartner,
    );
  }

  Future<void> generateInvite() async {
    state = state.copyWith(isBusy: true, clearError: true);
    final res = await _repo.createInvite();
    switch (res) {
      case Err(:final failure):
        state = state.copyWith(
          isBusy: false,
          errorMessage: _describeFailure(failure),
        );
      case Ok(:final value):
        state = state.copyWith(isBusy: false, activeInvite: value);
    }
  }

  Future<void> revokeInvite() async {
    final spaceId = state.space?.id;
    if (spaceId == null) return;
    state = state.copyWith(isBusy: true, clearError: true);
    final res = await _repo.revokeActiveInvites(spaceId);
    switch (res) {
      case Err(:final failure):
        state = state.copyWith(
          isBusy: false,
          errorMessage: _describeFailure(failure),
        );
      case Ok():
        state = state.copyWith(isBusy: false, clearInvite: true);
    }
  }

  Future<void> refreshSpace() async {
    state = state.copyWith(isBusy: true, clearError: true);
    final res = await _repo.fetchActiveSpace();
    switch (res) {
      case Err(:final failure):
        state = state.copyWith(
          isBusy: false,
          errorMessage: _describeFailure(failure),
        );
      case Ok(:final value):
        state = state.copyWith(
          isBusy: false,
          space: value,
          step: (value?.isPaired ?? false)
              ? PairingStep.paired
              : PairingStep.waitingForPartner,
        );
    }
  }

  Future<void> signOut() async {
    state = state.copyWith(isBusy: true, clearError: true);
    await _repo.signOut();
    await initialize();
  }
}
