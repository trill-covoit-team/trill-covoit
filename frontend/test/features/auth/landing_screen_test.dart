import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:trill_covoit/core/theme/app_theme.dart';
import 'package:trill_covoit/core/theme/tokens.dart';
import 'package:trill_covoit/features/auth/landing_screen.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  Widget createTestWidget({
    VoidCallback? onStart,
    VoidCallback? onLogin,
  }) {
    return MaterialApp(
      theme: AppTheme.light,
      home: LandingScreen(
        onStart: onStart,
        onLogin: onLogin,
      ),
    );
  }

  testWidgets(
    'LandingScreen affiche les éléments textuels et bénéfices',
    (tester) async {
      await tester.pumpWidget(createTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('TRILL Covoit’'), findsOneWidget);
      expect(
        find.text('Le covoiturage du quotidien, simple et économique'),
        findsOneWidget,
      );
      expect(
        find.text('Trajets domicile-travail, domicile-études ou occasionnels'),
        findsOneWidget,
      );
      expect(
        find.text('Partage transparent et équitable des frais'),
        findsOneWidget,
      );
      expect(
        find.text('Réduisez votre empreinte carbone à chaque trajet'),
        findsOneWidget,
      );
      expect(find.text('Commencer'), findsOneWidget);
      expect(find.text("J'ai déjà un compte"), findsOneWidget);
    },
  );

  testWidgets('Appuyer sur Commencer appelle onStart', (tester) async {
    var startCalled = false;

    await tester.pumpWidget(createTestWidget(
      onStart: () => startCalled = true,
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('landing-start-button')));
    await tester.pumpAndSettle();

    expect(startCalled, isTrue);
  });

  testWidgets("Appuyer sur J'ai déjà un compte appelle onLogin", (tester) async {
    var loginCalled = false;

    await tester.pumpWidget(createTestWidget(
      onLogin: () => loginCalled = true,
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('landing-login-button')));
    await tester.pumpAndSettle();

    expect(loginCalled, isTrue);
  });

  for (final height in [640.0, 800.0]) {
    testWidgets(
      'Le tracé et le sprite de véhicule s’adaptent sans collision à 360 × $height',
      (tester) async {
        tester.view.physicalSize = Size(360, height);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(createTestWidget());
        await tester.pumpAndSettle();

        final car = find.byKey(const ValueKey('welcome-car'));
        final carSvg = tester.widget<SvgPicture>(car);
        expect(carSvg.width, 28);
        expect(carSvg.colorFilter, isNull);
        expect(tester.getSize(car), const Size(28, 50));

        final rotation = tester.widget<Transform>(
          find.byKey(const ValueKey('welcome-car-rotation')),
        );
        final painter = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((paint) => paint.painter)
            .whereType<RoutePainter>()
            .first;

        final geometry = painter.geometry;
        final marker = geometry.marker;
        final angle = -marker.angle + math.pi / 2;
        expect(geometry.markerAngle, closeTo(angle, .0001));

        expect(rotation.transform.entry(0, 0), closeTo(math.cos(angle), .0001));
        expect(rotation.transform.entry(1, 0), closeTo(math.sin(angle), .0001));

        final metric = geometry.routeMetric;
        expect(
          [.45, .50, .55, .40, .35].any(
            (fraction) =>
                (marker.position -
                        metric
                            .getTangentForOffset(metric.length * fraction)!
                            .position)
                    .distance <
                .001,
          ),
          isTrue,
        );

        final bounds = Rect.fromCenter(
          center: marker.position,
          width: 28 * math.cos(angle).abs() + 50 * math.sin(angle).abs(),
          height: 28 * math.sin(angle).abs() + 50 * math.cos(angle).abs(),
        );

        for (final pin in geometry.pins) {
          expect(
            bounds.overlaps(
              Rect.fromLTRB(
                pin.dx - AppSpace.s12,
                pin.dy - AppSpace.s32,
                pin.dx + AppSpace.s12,
                pin.dy,
              ),
            ),
            isFalse,
          );
        }

        for (final label in geometry.labels) {
          expect(bounds.overlaps(label.bounds), isFalse);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
