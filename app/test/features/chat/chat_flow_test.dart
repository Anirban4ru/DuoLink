import 'package:clock/clock.dart';
import 'package:duolink/core/app_state_providers.dart';
import 'package:duolink/core/providers.dart';
import 'package:duolink/data/local/app_database.dart';
import 'package:duolink/data/local/chat_local_store.dart';
import 'package:duolink/data/local/settings_store.dart';
import 'package:duolink/data/platform/connectivity_monitor.dart';
import 'package:duolink/data/security/credential_store.dart';
import 'package:duolink/design_system/app_theme.dart';
import 'package:duolink/features/chat/application/chat_controller.dart';
import 'package:duolink/features/chat/data/chat_repository.dart';
import 'package:duolink/features/chat/domain/chat_models.dart';
import 'package:duolink/features/chat/presentation/conversation_screen.dart';
import 'package:duolink/features/pairing/application/pairing_controller.dart';
import 'package:duolink/features/pairing/data/pairing_repository.dart';
import 'package:duolink/features/pairing/domain/pairing_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ChatController outbox, catch-up, receipts & deletion', () {
    test(
      'offline send fails to queue, retries when back online without duplicate',
      () async {
        final db = AppDatabase.memory();
        final local = ChatLocalStore(db);
        final chatRepo = FakeChatRepository(isOnline: false);
        final net = FakeConnectivityMonitor(NetworkReachability.offline);
        final clock = Clock.fixed(DateTime.utc(2026, 12, 6, 14, 15));

        addTearDown(() async {
          await net.dispose();
          await chatRepo.dispose();
          await db.close();
        });

        final container = ProviderContainer(
          overrides: [
            clockProvider.overrideWithValue(clock),
            appDatabaseProvider.overrideWithValue(db),
            chatLocalStoreProvider.overrideWithValue(local),
            chatRepositoryProvider.overrideWithValue(chatRepo),
            connectivityMonitorProvider.overrideWithValue(net),
            initialAppSettingsProvider.overrideWithValue(const AppSettings()),
          ],
        );
        addTearDown(container.dispose);

        final ctrl = container.read(chatControllerProvider.notifier);
        await ctrl.bindSpace(spaceId: 'space-1', currentUserId: 'user-a');
        await ctrl.sendText('Hello offline');
        await Future<void>.delayed(const Duration(milliseconds: 20));

        var timeline = container.read(chatControllerProvider).timeline;
        expect(timeline.length, 1);
        expect(timeline.single.status, MessageDeliveryStatus.failed);
        expect(
          container.read(chatControllerProvider).connection,
          ConnectionBannerState.offline,
        );

        // Reconnect triggers automatic outbox flush + catch-up
        chatRepo.isOnline = true;
        net.emit(NetworkReachability.online);
        await Future<void>.delayed(const Duration(milliseconds: 40));

        timeline = container.read(chatControllerProvider).timeline;
        expect(timeline.length, 1);
        expect(timeline.single.status, MessageDeliveryStatus.sent);
        expect(timeline.single.seq, 1);
      },
    );

    test('incoming partner message + receipts + delete for everyone', () async {
      final db = AppDatabase.memory();
      final local = ChatLocalStore(db);
      final chatRepo = FakeChatRepository();
      final net = FakeConnectivityMonitor();
      final clock = Clock.fixed(DateTime.utc(2026, 12, 6, 14, 20));

      addTearDown(() async {
        await net.dispose();
        await chatRepo.dispose();
        await db.close();
      });

      final container = ProviderContainer(
        overrides: [
          clockProvider.overrideWithValue(clock),
          appDatabaseProvider.overrideWithValue(db),
          chatLocalStoreProvider.overrideWithValue(local),
          chatRepositoryProvider.overrideWithValue(chatRepo),
          connectivityMonitorProvider.overrideWithValue(net),
          initialAppSettingsProvider.overrideWithValue(const AppSettings()),
        ],
      );
      addTearDown(container.dispose);

      final ctrl = container.read(chatControllerProvider.notifier);
      await ctrl.bindSpace(spaceId: 'space-1', currentUserId: 'user-a');

      chatRepo.injectRemotePartnerMessage(
        ChatMessage(
          clientId: 'p1',
          spaceId: 'space-1',
          senderId: 'user-b',
          body: 'Hey from partner',
          createdAtUtc: clock.now(),
          status: MessageDeliveryStatus.sent,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(
        container.read(chatControllerProvider).timeline.single.body,
        'Hey from partner',
      );

      await ctrl.sendText('Reply test');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      final mine = container
          .read(chatControllerProvider)
          .timeline
          .lastWhere((m) => m.senderId == 'user-a');
      await ctrl.deleteForEveryone(mine);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final deleted = container
          .read(chatControllerProvider)
          .timeline
          .firstWhere((m) => m.clientId == mine.clientId);
      expect(deleted.isDeletedForEveryone, isTrue);
    });
  });

  testWidgets(
    'ConversationScreen displays partner header, sends text, and handles 2.0x text',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = AppDatabase.memory();
      final local = ChatLocalStore(db);
      final chatRepo = FakeChatRepository();
      final net = FakeConnectivityMonitor();
      final creds = CredentialStore(store: InMemorySecureStore());
      final clock = Clock.fixed(DateTime.utc(2026, 12, 6, 15));

      final pairedSpace = SpaceInfo(
        id: 'space-1',
        name: 'Our Space',
        members: [
          SpaceMember(
            id: 'm1',
            spaceId: 'space-1',
            userId: 'user-a',
            role: SpaceRole.owner,
            displayName: 'Alex',
            joinedAtUtc: clock.now(),
          ),
          SpaceMember(
            id: 'm2',
            spaceId: 'space-1',
            userId: 'user-b',
            role: SpaceRole.partner,
            displayName: 'Sam',
            joinedAtUtc: clock.now(),
          ),
        ],
      );
      final pairingRepo = FakePairingRepository(
        clock: clock,
        initialUserId: 'user-a',
        initialSpace: pairedSpace,
      );

      addTearDown(() async {
        await net.dispose();
        await chatRepo.dispose();
        await db.close();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clockProvider.overrideWithValue(clock),
            appDatabaseProvider.overrideWithValue(db),
            chatLocalStoreProvider.overrideWithValue(local),
            chatRepositoryProvider.overrideWithValue(chatRepo),
            pairingRepositoryProvider.overrideWithValue(pairingRepo),
            credentialStoreProvider.overrideWithValue(creds),
            connectivityMonitorProvider.overrideWithValue(net),
            initialAppSettingsProvider.overrideWithValue(const AppSettings()),
            settingsStoreProvider.overrideWithValue(
              SettingsStore(backend: InMemoryPrefsBackend()),
            ),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              return _BootstrapPairingAndConversation();
            },
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Sam'), findsOneWidget);
      expect(find.text('No messages yet'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Good evening!');
      await tester.tap(find.byTooltip('Send message'));
      await tester.pumpAndSettle();

      expect(find.text('Good evening!'), findsOneWidget);

      // Flush widget disposal timers cleanly before Drift db teardown.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 20));
    },
  );
}

class _BootstrapPairingAndConversation extends ConsumerStatefulWidget {
  @override
  ConsumerState<_BootstrapPairingAndConversation> createState() =>
      _BootstrapPairingAndConversationState();
}

class _BootstrapPairingAndConversationState
    extends ConsumerState<_BootstrapPairingAndConversation> {
  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_init).ignore();
  }

  Future<void> _init() async {
    await ref.read(pairingControllerProvider.notifier).initialize();
    await ref
        .read(chatControllerProvider.notifier)
        .bindSpace(spaceId: 'space-1', currentUserId: 'user-a');
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: buildDuoTheme(Brightness.dark),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: const TextScaler.linear(2),
        ),
        child: child!,
      ),
      home: const ConversationScreen(),
    );
  }
}
