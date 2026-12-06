import 'package:meta/meta.dart';

enum MessageDeliveryStatus { sending, sent, delivered, read, failed }

enum ConnectionBannerState { connected, connecting, reconnecting, offline }

@immutable
final class ChatMessage {
  const ChatMessage({
    required this.clientId,
    required this.spaceId,
    required this.senderId,
    required this.body,
    required this.createdAtUtc,
    required this.status,
    this.serverId,
    this.seq,
    this.replyToId,
    this.replyPreview,
    this.deliveredAtUtc,
    this.readAtUtc,
    this.deletedForEveryoneAtUtc,
  });

  final String clientId;
  final String? serverId;
  final String spaceId;
  final String senderId;
  final int? seq;
  final String body;
  final String? replyToId;
  final String? replyPreview;
  final DateTime createdAtUtc;
  final DateTime? deliveredAtUtc;
  final DateTime? readAtUtc;
  final DateTime? deletedForEveryoneAtUtc;
  final MessageDeliveryStatus status;

  bool get isDeletedForEveryone => deletedForEveryoneAtUtc != null;

  ChatMessage copyWith({
    String? serverId,
    int? seq,
    DateTime? deliveredAtUtc,
    DateTime? readAtUtc,
    DateTime? deletedForEveryoneAtUtc,
    MessageDeliveryStatus? status,
  }) {
    return ChatMessage(
      clientId: clientId,
      serverId: serverId ?? this.serverId,
      spaceId: spaceId,
      senderId: senderId,
      seq: seq ?? this.seq,
      body: body,
      replyToId: replyToId,
      replyPreview: replyPreview,
      createdAtUtc: createdAtUtc,
      deliveredAtUtc: deliveredAtUtc ?? this.deliveredAtUtc,
      readAtUtc: readAtUtc ?? this.readAtUtc,
      deletedForEveryoneAtUtc:
          deletedForEveryoneAtUtc ?? this.deletedForEveryoneAtUtc,
      status: status ?? this.status,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChatMessage &&
          clientId == other.clientId &&
          serverId == other.serverId &&
          seq == other.seq &&
          body == other.body &&
          status == other.status &&
          deliveredAtUtc == other.deliveredAtUtc &&
          readAtUtc == other.readAtUtc &&
          deletedForEveryoneAtUtc == other.deletedForEveryoneAtUtc;

  @override
  int get hashCode => Object.hash(
    clientId,
    serverId,
    seq,
    body,
    status,
    deliveredAtUtc,
    readAtUtc,
    deletedForEveryoneAtUtc,
  );
}
