import 'package:clock/clock.dart';
import 'package:duolink/core/logger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppLogger & LogSanitizer privacy guarantees', () {
    test('redacts message bodies, JWTs, SDP, ICE candidates, and secrets', () {
      final fixed = Clock.fixed(DateTime.utc(2026, 12, 6, 12));
      final logger = AppLogger(clock: fixed, enableConsoleInDebug: false)
        ..info('chat', 'message.send', <String, Object?>{
          'body': 'Super private message text',
          'access_token': 'secret-token-value',
          'sdp': 'v=0\r\no=- 123 2 IN IP4 127.0.0.1',
          'candidate':
              'candidate:1 1 UDP 2122252543 192.168.1.5 54321 typ host',
          'invite_code': 'ABCD-EFGH',
          'recovery_code': '1234-5678-9012-3456',
          'payload':
              'Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjMifQ.sig123',
          'raw_sdp_string': 'a=fingerprint:sha-256 AA:BB:CC',
          'safe_seq': 42,
        });

      final exported = logger.exportSanitizedJson();
      expect(exported, contains('"safe_seq": 42'));
      expect(exported, isNot(contains('Super private message text')));
      expect(exported, isNot(contains('secret-token-value')));
      expect(exported, isNot(contains('192.168.1.5')));
      expect(exported, isNot(contains('ABCD-EFGH')));
      expect(exported, isNot(contains('1234-5678-9012-3456')));
      expect(exported, isNot(contains('eyJhbGci')));
      expect(exported, isNot(contains('AA:BB:CC')));
    });

    test('bounds ring buffer to maxEntries', () {
      final logger = AppLogger(maxEntries: 5, enableConsoleInDebug: false);
      for (var i = 0; i < 12; i++) {
        logger.info('test', 'evt.$i');
      }
      expect(logger.recentEntries.length, 5);
      expect(logger.recentEntries.first.event, 'evt.7');
      expect(logger.recentEntries.last.event, 'evt.11');
    });
  });
}
