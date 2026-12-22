import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_hub/widgets/safe_network_image.dart';

void main() {
  Widget wrap(Widget child) {
    return MaterialApp(home: Scaffold(body: Center(child: child)));
  }

  group('SafeNetworkImage', () {
    for (final invalidUrl in <String?>[
      null,
      '',
      '   ',
      'ftp://example.com/image.png',
      'not-a-url',
      'https://',
      '/relative/path.png',
    ]) {
      testWidgets(
        'renders fallback icon without throwing for ${invalidUrl == null ? 'null' : '"$invalidUrl"'}',
        (tester) async {
          await tester.pumpWidget(
            wrap(SafeNetworkImage(imageUrl: invalidUrl, width: 80, height: 80)),
          );

          expect(tester.takeException(), isNull);
          expect(find.byIcon(Icons.image_outlined), findsOneWidget);
          expect(find.byType(Image), findsNothing);
        },
      );
    }

    testWidgets('uses custom fallbackIcon, colors, and borderRadius', (
      tester,
    ) async {
      const customBg = Colors.blueGrey;
      const customIconColor = Colors.white;
      final radius = BorderRadius.circular(12);

      await tester.pumpWidget(
        wrap(
          SafeNetworkImage(
            imageUrl: null,
            width: 100,
            height: 50,
            borderRadius: radius,
            fallbackIcon: Icons.broken_image,
            backgroundColor: customBg,
            iconColor: customIconColor,
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      final clip = tester.widget<ClipRRect>(find.byType(ClipRRect));
      expect(clip.borderRadius, radius);

      final container = tester.widget<Container>(find.byType(Container));
      expect(container.color, customBg);

      final icon = tester.widget<Icon>(find.byIcon(Icons.broken_image));
      expect(icon.color, customIconColor);
      expect(icon.size, 20.0);
    });
  });

  group('SafeAvatar', () {
    for (final invalidUrl in <String?>[
      null,
      '',
      '   ',
      'ftp://example.com/avatar.png',
      'not-a-url',
      'http://',
    ]) {
      testWidgets(
        'renders fallbackText without throwing for ${invalidUrl == null ? 'null' : '"$invalidUrl"'}',
        (tester) async {
          await tester.pumpWidget(
            wrap(SafeAvatar(imageUrl: invalidUrl, fallbackText: 'Jane Doe')),
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(CircleAvatar), findsOneWidget);
          expect(find.text('JD'), findsOneWidget);
          expect(find.byType(Image), findsNothing);
        },
      );
    }

    testWidgets('preserves short fallbackText uppercased', (tester) async {
      await tester.pumpWidget(
        wrap(const SafeAvatar(imageUrl: '', fallbackText: 'ab')),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('AB'), findsOneWidget);
    });

    testWidgets('renders question mark when fallbackText is null or blank', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(const SafeAvatar(imageUrl: null, fallbackText: null)),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('?'), findsOneWidget);

      await tester.pumpWidget(
        wrap(const SafeAvatar(imageUrl: '', fallbackText: '   ')),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('?'), findsOneWidget);
    });

    testWidgets('applies custom radius, backgroundColor, and textColor', (
      tester,
    ) async {
      const customBg = Colors.teal;
      const customText = Colors.white;

      await tester.pumpWidget(
        wrap(
          const SafeAvatar(
            imageUrl: null,
            radius: 30,
            fallbackText: 'Alice Tan',
            backgroundColor: customBg,
            textColor: customText,
          ),
        ),
      );

      final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      expect(avatar.radius, 30);
      expect(avatar.backgroundColor, customBg);

      final text = tester.widget<Text>(find.text('AT'));
      expect(text.style?.color, customText);
    });
  });
}
