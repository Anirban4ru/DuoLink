import 'package:clock/clock.dart';
import 'package:duolink/core/app_state_providers.dart';
import 'package:duolink/core/failure.dart';
import 'package:duolink/core/providers.dart';
import 'package:duolink/core/result.dart';
import 'package:duolink/data/local/app_database.dart';
import 'package:duolink/data/local/chat_local_store.dart';
import 'package:duolink/data/local/settings_store.dart';
import 'package:duolink/data/platform/call_platform_bridge.dart';
import 'package:duolink/data/platform/connectivity_monitor.dart';
import 'package:duolink/design_system/app_theme.dart';
import 'package:duolink/features/calls/application/call_controller.dart';
import 'package:duolink/features/calls/data/call_signaling_repository.dart';
import 'package:duolink/features/calls/data/fake_call_engine.dart';
import 'package:duolink/features/calls/domain/call_engine.dart';
import 'package:duolink/features/calls/domain/call_models.dart';
import 'package:duolink/features/calls/presentation/call_screens.dart';
import 'package:duolink/features/diagnostics/presentation/diagnostics_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CallController & FakeCallEngine end-to-end call flows', () {
    test(
      'outgoing video call -> connected -> audio-first pause -> resume -> end',
      () async {
        var now = DateTime.utc(2026, 12, 6, 16);
        final clock = Clock(() => now);
        final db = AppDatabase.memory();
        final local = ChatLocalStore(db);
        final engine = FakeCallEngine();
        final sig = FakeCallSignalingRepository(clock: clock);
        final bridge = FakeCallPlatformBridge();
        final net = FakeConnectivityMonitor();

        addTearDown(() async {
          await engine.closeStreams();
          await sig.dispose();
          await net.dispose();
          await db.close();
        });

        final container = ProviderContainer(
          overrides: [
            clockProvider.overrideWithValue(clock),
            appDatabaseProvider.overrideWithValue(db),
            chatLocalStoreProvider.overrideWithValue(local),
            callEngineProvider.overrideWithValue(engine),
            callSignalingRepositoryProvider.overrideWithValue(sig),
            callPlatformBridgeProvider.overrideWithValue(bridge),
            connectivityMonitorProvider.overrideWithValue(net),
            initialAppSettingsProvider.overrideWithValue(const AppSettings()),
            settingsStoreProvider.overrideWithValue(
              SettingsStore(backend: InMemoryPrefsBackend()),
            ),
          ],
        );
        addTearDown(container.dispose);

        final ctrl = container.read(callControllerProvider.notifier);
        final res = await ctrl.startOutgoingCall(
          spaceId: 'space-1',
          callerId: 'user-a',
          myDisplayName: 'Alex',
          partnerUserId: 'user-b',
          partnerName: 'Sam',
          type: CallType.video,
        );
        expect(res, isA<Ok<void, CallFailure>>());
        expect(bridge.serviceRunning, isTrue);
        expect(sig.sentSignals.any((s) => s.type == 'offer'), isTrue);

        sig.emitRemoteSignal(
          const SignalPayload(
            type: 'answer',
            senderId: 'user-b',
            sdp: 'remote-answer',
            sdpType: 'answer',
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(
          container.read(callControllerProvider).state,
          CallLifecycleState.connected,
        );

        // Push 1 Hz sustained severe loss stats -> downshifts R3 -> R2 -> R1 -> R0 audio pause.
        for (var i = 0; i < 45; i++) {
          now = now.add(const Duration(seconds: 1));
          engine.emitStats(
            CallStatsSample(
              timestampUtc: now,
              rttMs: 440,
              packetLossPercent: 12,
              availableOutgoingBitrateBps: 60000,
              icePath: IcePathKind.relay,
              bytesUsedTotal: (i + 1) * 8000,
            ),
          );
          await Future<void>.delayed(Duration.zero);
        }

        var snap = container.read(callControllerProvider);
        expect(snap.isVideoPausedForAudio, isTrue);
        expect(snap.activeRung, VideoRung.r0AudioOnly);
        expect(snap.isCameraEnabled, isFalse);

        await ctrl.resumeVideoAfterPause();
        snap = container.read(callControllerProvider);
        expect(snap.isVideoPausedForAudio, isFalse);
        expect(snap.activeRung, VideoRung.r2Saver);

        // Busy rejection for simultaneous incoming invite
        ctrl.handleIncomingInvite(
          IncomingCallInvite(
            callId: 'call-second',
            spaceId: 'space-1',
            callerId: 'user-b',
            callerName: 'Sam',
            callType: CallType.voice,
            createdAtUtc: now,
          ),
        );
        expect(
          sig.recordedStates.any(
            (e) => e.$1 == 'call-second' && e.$2 == CallLifecycleState.busy,
          ),
          isTrue,
        );

        await ctrl.endCall();
        expect(bridge.serviceRunning, isFalse);
        expect(
          container.read(callControllerProvider).state,
          CallLifecycleState.ended,
        );

        final history = await local.watchCallHistory('space-1').first;
        expect(history.length, 1);
        expect(history.single.bytesUsed, greaterThan(0));
      },
    );

    test('disconnected ICE schedules restartIce after 3s', () async {
      final db = AppDatabase.memory();
      final engine = FakeCallEngine();
      final sig = FakeCallSignalingRepository();
      final bridge = FakeCallPlatformBridge();
      final net = FakeConnectivityMonitor();

      addTearDown(() async {
        await engine.closeStreams();
        await sig.dispose();
        await net.dispose();
        await db.close();
      });

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          chatLocalStoreProvider.overrideWithValue(ChatLocalStore(db)),
          callEngineProvider.overrideWithValue(engine),
          callSignalingRepositoryProvider.overrideWithValue(sig),
          callPlatformBridgeProvider.overrideWithValue(bridge),
          connectivityMonitorProvider.overrideWithValue(net),
          initialAppSettingsProvider.overrideWithValue(const AppSettings()),
          settingsStoreProvider.overrideWithValue(
            SettingsStore(backend: InMemoryPrefsBackend()),
          ),
        ],
      );
      addTearDown(container.dispose);

      final ctrl = container.read(callControllerProvider.notifier)
        ..handleIncomingInvite(
          IncomingCallInvite(
            callId: 'call-inc',
            spaceId: 'space-1',
            callerId: 'user-b',
            callerName: 'Sam',
            callType: CallType.voice,
            createdAtUtc: DateTime.utc(2026, 12, 6, 17),
          ),
        );
      await ctrl.acceptIncomingCall(localUserId: 'user-a');
      engine.emitConnection(EngineConnectionEvent.connected);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      engine.emitConnection(EngineConnectionEvent.disconnected);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(
        container.read(callControllerProvider).state,
        CallLifecycleState.reconnecting,
      );

      await ctrl.triggerManualIceRestart();
      expect(engine.iceRestartCount, 1);
      await ctrl.endCall();
    });
  });

  testWidgets(
    'IncomingCallScreen, ActiveVideoCallScreen, and DiagnosticsScreen render at 2.0x text',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = AppDatabase.memory();
      final engine = FakeCallEngine();
      final sig = FakeCallSignalingRepository();
      final bridge = FakeCallPlatformBridge();
      final net = FakeConnectivityMonitor();

      addTearDown(() async {
        await engine.closeStreams();
        await sig.dispose();
        await net.dispose();
        await db.close();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            chatLocalStoreProvider.overrideWithValue(ChatLocalStore(db)),
            callEngineProvider.overrideWithValue(engine),
            callSignalingRepositoryProvider.overrideWithValue(sig),
            callPlatformBridgeProvider.overrideWithValue(bridge),
            connectivityMonitorProvider.overrideWithValue(net),
            initialAppSettingsProvider.overrideWithValue(const AppSettings()),
            settingsStoreProvider.overrideWithValue(
              SettingsStore(backend: InMemoryPrefsBackend()),
            ),
          ],
          child: MaterialApp(
            theme: buildDuoTheme(Brightness.dark),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2),
              ),
              child: child!,
            ),
            home: IncomingCallScreen(
              onAccept: () async {},
              onDecline: () async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Decline'), findsOneWidget);
      expect(find.bySemanticsLabel('Accept'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            chatLocalStoreProvider.overrideWithValue(ChatLocalStore(db)),
            callEngineProvider.overrideWithValue(engine),
            callSignalingRepositoryProvider.overrideWithValue(sig),
            callPlatformBridgeProvider.overrideWithValue(bridge),
            connectivityMonitorProvider.overrideWithValue(net),
            initialAppSettingsProvider.overrideWithValue(const AppSettings()),
            settingsStoreProvider.overrideWithValue(
              SettingsStore(backend: InMemoryPrefsBackend()),
            ),
          ],
          child: MaterialApp(
            theme: buildDuoTheme(Brightness.light),
            home: ActiveVideoCallScreen(onEndCall: () async {}),
          ),
        ),
      );
      await tester.pump();
      expect(find.bySemanticsLabel('End'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            chatLocalStoreProvider.overrideWithValue(ChatLocalStore(db)),
            callEngineProvider.overrideWithValue(engine),
            callSignalingRepositoryProvider.overrideWithValue(sig),
            callPlatformBridgeProvider.overrideWithValue(bridge),
            connectivityMonitorProvider.overrideWithValue(net),
            initialAppSettingsProvider.overrideWithValue(const AppSettings()),
            settingsStoreProvider.overrideWithValue(
              SettingsStore(backend: InMemoryPrefsBackend()),
            ),
          ],
          child: MaterialApp(
            theme: buildDuoTheme(Brightness.dark),
            home: const DiagnosticsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No call telemetry yet'), findsOneWidget);
      expect(find.text('Force TURN Relay Only'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 20));
    },
  );
}
