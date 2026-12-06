import 'package:duolink/design_system/app_theme.dart';
import 'package:duolink/design_system/widgets/duo_button.dart';
import 'package:duolink/design_system/widgets/gallery_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const viewports = <Size>[
    Size(320, 640),
    Size(360, 800),
    Size(412, 915),
  ];

  for (final brightness in Brightness.values) {
    for (final viewport in viewports) {
      testWidgets(
        'DesignGalleryScreen renders without overflow ($brightness, $viewport, 2x text)',
        (tester) async {
          await tester.binding.setSurfaceSize(viewport);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            MaterialApp(
              theme: buildDuoTheme(brightness),
              builder: (context, child) {
                return MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: const TextScaler.linear(2),
                    boldText: true,
                    disableAnimations: true,
                  ),
                  child: child ?? const SizedBox.shrink(),
                );
              },
              home: DesignGalleryScreen(onToggleBrightness: () {}),
            ),
          );
          await tester.pumpAndSettle();

          for (final button in find.byType(DuoButton).evaluate()) {
            final size = button.size;
            expect(size, isNotNull);
            expect(size!.height, greaterThanOrEqualTo(48));
            expect(size.width, greaterThanOrEqualTo(48));
          }

          await tester.scrollUntilVisible(
            find.text('Mute'),
            120,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();

          for (final callBtn in find.byType(DuoCallCircleButton).evaluate()) {
            final size = callBtn.size;
            expect(size, isNotNull);
            expect(size!.width, greaterThanOrEqualTo(56));
          }

          expect(find.bySemanticsLabel('Mute'), findsOneWidget);
          expect(find.bySemanticsLabel('Speaker'), findsOneWidget);
          expect(find.bySemanticsLabel('End'), findsOneWidget);

          // Scroll through the rest of the gallery to catch any bottom overflows.
          await tester.scrollUntilVisible(
            find.text('No messages yet'),
            120,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(find.text('No messages yet'), findsOneWidget);
        },
      );
    }
  }
}
