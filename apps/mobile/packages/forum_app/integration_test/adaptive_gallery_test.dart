// Run once per simulator posture using flutter drive with
// --driver=test_driver/integration_driver.dart --dart-define=YOURTJ_ENVIRONMENT=dev.
// Set YOURTJ_TEST_ARTIFACTS to a fresh output directory for each run.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/src/storage/user_work_database.dart';
import 'package:integration_test/integration_test.dart';

import '../test/fixtures/adaptive_gallery.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets('adaptive screens on native ${brightness.name}', (
      tester,
    ) async {
      final db = UserWorkDatabase(NativeDatabase.memory());
      UserWorkDatabase.setInstanceForTesting(db);
      addTearDown(() async {
        UserWorkDatabase.setInstanceForTesting(null);
        await db.close();
      });
      var prepared = false;
      await captureAdaptiveGallery(tester, brightness, (name) async {
        if (!prepared && Platform.isAndroid) {
          await binding.convertFlutterSurfaceToImage();
          await tester.pumpAndSettle();
        }
        prepared = true;
        final window = MediaQueryData.fromView(tester.view);
        debugPrint(
          'ADAPTIVE_GALLERY ${brightness.name} $name size=${window.size} padding=${window.padding} synthetic=true',
        );
        await binding.takeScreenshot('native-${brightness.name}-$name');
      });
    });
  }
}
