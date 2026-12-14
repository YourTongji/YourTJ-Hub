import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ui_kit/ui_kit.dart';

/// Run on the iOS engine. Host widget tests cannot render the Impeller filter.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final brightness in Brightness.values) {
    for (final tier in [GfOpticalTier.tierA, GfOpticalTier.tierB]) {
      final name = 'sheet-${brightness.name}-${tier.name}';
      testWidgets(
        '$name blurs strokes up to the screen edge',
        (tester) async {
          if (tier == GfOpticalTier.tierA && GfGlassShaderCache.isSupported) {
            expect(await GfGlassShaderCache.warmUp(), isNotNull);
          }
          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: gfThemeData(brightness, defaultTier: tier),
              home: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(painter: _Stripes()),
                  for (final edge in [
                    Alignment.topCenter,
                    Alignment.bottomCenter,
                  ])
                    Align(
                      alignment: edge,
                      child: const SizedBox(
                        width: 240,
                        child: GfBottomSheet(
                          floating: true,
                          showDragHandle: false,
                          height: 120,
                          child: SizedBox.expand(),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();
          // Let the first iOS launch frame finish fading before capture.
          await tester.pump(const Duration(milliseconds: 500));
          final bytes = await binding.takeScreenshot(name);
          final image = await decodeImageFromList(Uint8List.fromList(bytes));
          addTearDown(image.dispose);
          final pixels = (await image.toByteData())!;
          final scale =
              image.width /
              (tester.view.physicalSize.width / tester.view.devicePixelRatio);

          // The background alternates black and white every four points. Sample
          // a single channel across each row, well clear of the rounded corners.
          int contrast(int y) {
            final center = y * image.width + image.width ~/ 2;
            final values = [
              for (int x = -48; x <= 48; x++)
                pixels.getUint8(4 * (center + (x * scale).round())),
            ]..sort();
            return values.last - values.first;
          }

          // Check the exposed stripes first so a blank capture cannot pass.
          expect(contrast(image.height ~/ 2), greaterThan(220));
          for (final distance in [4, 8, 16, 26, 60]) {
            final offset = (distance * scale).round();
            for (final row in [offset, image.height - 1 - offset]) {
              // Allow small differences in blur sampling, up to 5% of 255.
              expect(contrast(row), lessThan(13), reason: '$name row $row');
            }
          }
        },
        skip: defaultTargetPlatform != TargetPlatform.iOS,
      );
    }
  }
}

class _Stripes extends CustomPainter {
  @override
  void paint(ui.Canvas canvas, ui.Size size) {
    canvas.drawColor(Colors.white, ui.BlendMode.src);
    final ink = Paint()..color = Colors.black;
    for (double x = 0; x < size.width; x += 8) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 4, size.height), ink);
    }
  }

  @override
  bool shouldRepaint(_Stripes oldDelegate) => false;
}
