import 'package:meta/meta.dart';

enum SpaceRole { owner, partner }

@immutable
final class SpaceMember {
  const SpaceMember({
    required this.id,
    required this.spaceId,
    required this.userId,
    required this.role,
    required this.displayName,
    required this.joinedAtUtc,
    this.revokedAtUtc,
  });

  final String id;
  final String spaceId;
  final String userId;
  final SpaceRole role;
  final String displayName;
  final DateTime joinedAtUtc;
  final DateTime? revokedAtUtc;

  bool get isActive => revokedAtUtc == null;
}

@immutable
final class SpaceInfo {
  const SpaceInfo({
    required this.id,
    required this.name,
    required this.members,
    this.retentionDays,
  });

  final String id;
  final String name;
  final int? retentionDays;
  final List<SpaceMember> members;

  SpaceMember? partnerOf(String currentUserId) {
    for (final m in members) {
      if (m.userId != currentUserId && m.isActive) return m;
    }
    return null;
  }

  bool get isPaired => members.where((m) => m.isActive).length == 2;
}

@immutable
final class ActiveInvite {
  const ActiveInvite({
    required this.inviteId,
    required this.code,
    required this.expiresAtUtc,
  });

  final String inviteId;
  final String code;
  final DateTime expiresAtUtc;
}

@immutable
final class DeviceSessionInfo {
  const DeviceSessionInfo({
    required this.id,
    required this.userId,
    required this.deviceId,
    required this.deviceLabel,
    required this.platform,
    required this.updatedAtUtc,
    this.revokedAtUtc,
  });

  final String id;
  final String userId;
  final String deviceId;
  final String deviceLabel;
  final String platform;
  final DateTime updatedAtUtc;
  final DateTime? revokedAtUtc;

  bool get isRevoked => revokedAtUtc != null;
}
