/// Base sealed failure type carrying a stable machine code (never UI prose).
sealed class Failure {
  const Failure();
  String get code;
}

sealed class AuthFailure extends Failure {
  const AuthFailure();
}

final class AuthInvalidCredentials extends AuthFailure {
  const AuthInvalidCredentials();
  @override
  String get code => 'auth.invalid_credentials';
}

final class AuthSessionExpired extends AuthFailure {
  const AuthSessionExpired();
  @override
  String get code => 'auth.session_expired';
}

final class AuthNotConfigured extends AuthFailure {
  const AuthNotConfigured();
  @override
  String get code => 'auth.not_configured';
}

final class AuthUnknown extends AuthFailure {
  const AuthUnknown();
  @override
  String get code => 'auth.unknown';
}

sealed class PairingFailure extends Failure {
  const PairingFailure();
}

final class InviteExpired extends PairingFailure {
  const InviteExpired();
  @override
  String get code => 'pairing.invite_expired';
}

final class InviteAlreadyUsed extends PairingFailure {
  const InviteAlreadyUsed();
  @override
  String get code => 'pairing.invite_already_used';
}

final class InviteTooManyAttempts extends PairingFailure {
  const InviteTooManyAttempts();
  @override
  String get code => 'pairing.too_many_attempts';
}

final class SpaceAlreadyFull extends PairingFailure {
  const SpaceAlreadyFull();
  @override
  String get code => 'pairing.space_full';
}

final class InviteInvalid extends PairingFailure {
  const InviteInvalid();
  @override
  String get code => 'pairing.invite_invalid';
}

final class PairingOperationFailed extends PairingFailure {
  const PairingOperationFailed(this.reasonCode);
  final String reasonCode;
  @override
  String get code => 'pairing.$reasonCode';
}

sealed class ChatFailure extends Failure {
  const ChatFailure();
}

final class ChatOfflineQueued extends ChatFailure {
  const ChatOfflineQueued();
  @override
  String get code => 'chat.offline_queued';
}

final class ChatSendRejected extends ChatFailure {
  const ChatSendRejected();
  @override
  String get code => 'chat.send_rejected';
}

final class ChatStorageFailure extends ChatFailure {
  const ChatStorageFailure();
  @override
  String get code => 'chat.storage_error';
}

sealed class CallFailure extends Failure {
  const CallFailure();
}

final class CallPermissionDenied extends CallFailure {
  const CallPermissionDenied(this.capability);
  final String capability;
  @override
  String get code => 'call.permission_denied';
}

final class CallAlreadyActive extends CallFailure {
  const CallAlreadyActive();
  @override
  String get code => 'call.already_active';
}

final class CallTurnUnavailable extends CallFailure {
  const CallTurnUnavailable();
  @override
  String get code => 'call.turn_unavailable';
}

final class CallSignalingFailure extends CallFailure {
  const CallSignalingFailure();
  @override
  String get code => 'call.signaling_failed';
}

final class CallIceFailed extends CallFailure {
  const CallIceFailed();
  @override
  String get code => 'call.ice_failed';
}

sealed class StorageFailure extends Failure {
  const StorageFailure();
}

final class SecureStorageUnavailable extends StorageFailure {
  const SecureStorageUnavailable();
  @override
  String get code => 'storage.unavailable';
}

final class SecureStorageCorrupt extends StorageFailure {
  const SecureStorageCorrupt();
  @override
  String get code => 'storage.corrupt';
}
