import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import 'package:tripshare/screens/welcome_screen.dart';
import 'package:tripshare/theme.dart';
import 'package:tripshare/widgets/logo.dart';
import 'package:tripshare/widgets/pale_background.dart';

Widget _show(Widget child) => MaterialApp(
  theme: buildAppTheme(),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('logo: the airplane in a blue square, then the name', (
    tester,
  ) async {
    await tester.pumpWidget(_show(const TripShareLogo(size: 50)));

    expect(find.text('TripShare'), findsOneWidget);
    final icon = tester.widget<Icon>(find.byType(Icon));
    expect(icon.icon, PhosphorIconsFill.airplaneTilt);
    expect(icon.color, Colors.white);

    final square = tester.widget<Container>(find.byType(Container));
    expect((square.decoration! as BoxDecoration).color, AppColors.blue);
    expect(tester.getSize(find.byType(Container)), const Size(50, 50));
  });

  testWidgets('logo shrinks in a narrow space instead of overflowing', (
    tester,
  ) async {
    await tester.pumpWidget(
      _show(const SizedBox(width: 120, child: TripShareLogo(size: 48))),
    );

    expect(tester.takeException(), isNull); // no overflow error
    // getRect gives the size on screen, after the FittedBox scaling.
    expect(tester.getRect(find.byType(Row)).width, lessThanOrEqualTo(120));
  });

  testWidgets('pale background: a top-to-bottom gradient filling the screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: PaleBackground(child: const Text('inside'))),
    );

    expect(find.text('inside'), findsOneWidget);
    final box = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(PaleBackground),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    final gradient = (box.decoration as BoxDecoration).gradient!;
    expect(gradient.colors, [AppColors.paleTop, AppColors.paleBottom]);
    // It fills the whole test screen (800 x 600).
    expect(tester.getSize(find.byType(PaleBackground)), const Size(800, 600));
  });

  test('fields and buttons are pills', () {
    final theme = buildAppTheme();
    final border = theme.inputDecorationTheme.enabledBorder!;
    expect(border, isA<OutlineInputBorder>());
    expect(
      (border as OutlineInputBorder).borderRadius,
      const BorderRadius.all(Radius.circular(28)),
    );
    expect(
      theme.filledButtonTheme.style!.shape!.resolve({}),
      const StadiumBorder(),
    );
    expect(
      theme.filledButtonTheme.style!.minimumSize!.resolve({}),
      const Size.fromHeight(52),
    );
  });

  group('Welcome layout', () {
    Future<void> showWelcome(WidgetTester tester, Size screen) async {
      tester.view.physicalSize = screen;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(theme: buildAppTheme(), home: const WelcomeScreen()),
      );
    }

    testWidgets('a phone screen: 6 tiles, the middle column cut at the top', (
      tester,
    ) async {
      await showWelcome(tester, const Size(412, 915));

      final grid = find.byType(WelcomePhotoGrid);
      final tiles = find.descendant(
        of: grid,
        matching: find.byType(Positioned),
      );
      expect(tiles, findsNWidgets(6));
      // The middle column starts above the grid (cut by the edge).
      final gridTop = tester.getRect(grid).top;
      final tops = [
        for (var i = 0; i < 6; i++) tester.getRect(tiles.at(i)).top,
      ];
      expect(tops.where((top) => top < gridTop), hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('each tile shows its own photo', (tester) async {
      await showWelcome(tester, const Size(412, 915));

      final images = tester.widgetList<Image>(find.byType(Image));
      expect(images.map((image) => (image.image as AssetImage).assetName), [
        for (var i = 0; i < 6; i++) WelcomePhotoGrid.photoPath(i),
      ]);
    });

    test('the photos are bundled JPEGs with no EXIF (no GPS)', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      for (var i = 0; i < 6; i++) {
        final bytes = (await rootBundle.load(
          WelcomePhotoGrid.photoPath(i),
        )).buffer.asUint8List();
        // Every JPEG starts with FF D8.
        expect(bytes.sublist(0, 2), [0xFF, 0xD8]);
        // EXIF (where GPS lives) is a block that starts with "Exif".
        final head = String.fromCharCodes(bytes.take(4096));
        expect(head, isNot(contains('Exif')));
      }
    });

    testWidgets('a short screen: no photos, no overflow', (tester) async {
      await showWelcome(tester, const Size(900, 400));

      expect(find.byType(WelcomePhotoGrid), findsNothing);
      expect(find.text('Get started'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
