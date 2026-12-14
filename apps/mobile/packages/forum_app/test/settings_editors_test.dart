import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:image/image.dart' as img;
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/pages/settings/account_closure_dialog.dart';
import 'package:forum_app/src/pages/settings/password_edit_page.dart';
import 'package:forum_app/src/pages/settings/profile_edit_dialog.dart';
import 'package:forum_app/src/pages/settings/session_device_label.dart';
import 'package:forum_app/src/pages/settings/username_edit_dialog.dart';
import 'package:ui_kit/ui_kit.dart';
import 'pages_behavior_test.dart' show settingsPayloadJson;
import 'test_font_helpers.dart' show loadTestFonts;

Future<void> openEditor(
  WidgetTester tester,
  Widget page, {
  double scale = 1,
  Locale locale = const Locale('en'),
  Brightness brightness = Brightness.light,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: gfThemeData(brightness),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => page)),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

Future<void> chooseProfileImage(
  WidgetTester tester, {
  required bool cover,
}) async {
  await tester.drag(find.byType(ListView).first, const Offset(0, 2000));
  await tester.pumpAndSettle();
  final key = cover ? 'cover' : 'avatar';
  final picker = find.byKey(Key('profile-edit-$key'));
  await tester.ensureVisible(picker);
  await tester.tap(picker);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey('profile-sheet-$key-gallery')));
  await tester.pumpAndSettle();
}

Future<void> openProfileLinks(WidgetTester tester) async {
  final row = find.byKey(const Key('profile-website-row'));
  await tester.scrollUntilVisible(
    row,
    250,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  expect(row.hitTestable(), findsOneWidget);
  await tester.tap(row);
  await tester.pumpAndSettle();
}

void main() {
  for (final closure in [false, true]) {
    testWidgets(
      'short account dialog keeps the full field visible closure=$closure',
      (tester) async {
        const vertical = Rect.fromLTRB(455.5, 0, 495.5, 669);
        const horizontal = Rect.fromLTRB(0, 455.5, 669, 495.5);
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = const Size(678, 422)
          ..viewPadding = const FakeViewPadding(right: 84, bottom: 34)
          ..padding = const FakeViewPadding(right: 84, bottom: 34);
        addTearDown(tester.view.reset);
        late BuildContext host;
        await tester.pumpWidget(
          MaterialApp(
            theme: gfThemeData(Brightness.light),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) {
              final media = MediaQuery.of(context);
              final folds = [
                if (media.size == const Size(951, 669)) vertical,
                if (media.size == const Size(669, 951)) horizontal,
              ];
              return FoldableLayoutScope(
                metrics: FoldableLayoutMetrics.resolve(
                  size: media.size,
                  safeArea: media.viewPadding,
                  nativeWindow: GfNativeWindowSnapshot(
                    size: media.size,
                    safeArea: media.viewPadding,
                    divisionRects: folds,
                  ),
                ),
                child: child!,
              );
            },
            home: Builder(
              builder: (context) {
                host = context;
                return const Scaffold();
              },
            ),
          ),
        );
        unawaited(
          showDialog<void>(
            context: host,
            builder: (_) => closure
                ? const AccountClosureDialog()
                : UsernameEditDialog(username: 'alice', onSave: (_) async {}),
          ),
        );
        await tester.pumpAndSettle();
        final field = find.byType(TextField);
        final initial = tester.getRect(
          find
              .ancestor(of: field, matching: find.byType(SingleChildScrollView))
              .first,
        );
        expect(
          tester.getBottomRight(field).dy,
          lessThanOrEqualTo(initial.bottom + .1),
        );
        expect(field.hitTestable(), findsOneWidget);
        await tester.tap(field);
        await tester.pumpAndSettle();
        // Simulate the Duo cover with its dev notice, and the shorter
        // landscape password keyboard viewport on iPhone 18 Pro.
        const cover = FakeViewPadding(right: 84);
        const pro = FakeViewPadding(left: 62, right: 62);
        for (final (size, insets, keyboard) in [
          (const Size(678, 422), cover, closure ? 230.0 : 193.0),
          if (closure) (const Size(874, 402), pro, 224.0),
          (const Size(466, 634), cover, 265.0),
          (const Size(466, 634), cover, 304.0),
          (const Size(951, 669), cover, 0.0),
          (const Size(951, 669), cover, 227.0),
          (const Size(951, 669), const FakeViewPadding(left: 84), 227.0),
          (const Size(669, 951), const FakeViewPadding(top: 82), 0.0),
          (const Size(669, 951), const FakeViewPadding(top: 82), 495.5),
        ]) {
          tester.view
            ..physicalSize = size
            ..viewPadding = insets
            ..padding = insets
            ..viewInsets = FakeViewPadding(bottom: keyboard);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final scroll = find
              .ancestor(of: field, matching: find.byType(SingleChildScrollView))
              .first;
          final area = tester.getRect(scroll);
          final edit = tester.getRect(find.byType(EditableText));
          final dialog = tester.getRect(find.byType(GfAlertDialog));
          if (size.width == 951 || size.width == 669) {
            final fold = size.width == 951 ? vertical : horizontal;
            expect(
              dialog.overlaps(fold),
              isFalse,
              reason: '$dialog crosses $fold',
            );
            expect(dialog.bottom, lessThanOrEqualTo(size.height - keyboard));
            expect(
              tester
                  .widget<EditableText>(find.byType(EditableText))
                  .focusNode
                  .hasFocus,
              isTrue,
            );
          }
          expect(edit.top, greaterThanOrEqualTo(area.top));
          expect(edit.bottom, lessThanOrEqualTo(area.bottom));
          if (closure) {
            final warning = find.textContaining('注销不可撤销');
            expect(
              tester.getTopLeft(warning).dy,
              greaterThanOrEqualTo(area.top - .1),
            );
            expect(
              tester.getBottomRight(field).dy,
              lessThanOrEqualTo(area.bottom + .1),
            );
            expect(
              find.byType(GfDropdownButtonFormField<String>).hitTestable(),
              findsOneWidget,
            );
          } else {
            final title = find.text('用户名').first;
            expect(tester.getTopLeft(title).dy, greaterThanOrEqualTo(area.top));
          }
          expect(find.text('取消').hitTestable(), findsOneWidget);
        }
        await tester.tap(find.text('取消'));
        await tester.pumpAndSettle();
        expect(field, findsNothing);
      },
    );
  }

  SettingsUserPayload user() => SettingsUserPayload.fromJson(
    (settingsPayloadJson()['props'] as Map)['user'] as Map<String, dynamic>,
  );
  final harmony = TargetPlatform.values
      .where((platform) => platform.name == 'ohos')
      .firstOrNull;
  for (final brightness in Brightness.values) {
    for (final width in [320.0, 390.0]) {
      testWidgets(
        'Harmony settings pixels match Android ${brightness.name} width $width',
        (tester) async {
          tester.view.physicalSize = Size(width, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(() => debugDefaultTargetPlatformOverride = null);
          await loadTestFonts(tester);
          final pages = <String, Widget Function()>{
            'profile': () =>
                ProfileEditPage(user: user(), onSave: (_) async {}),
            'password': () => PasswordEditPage(onSave: (_, _) async {}),
            'closure': () => const Scaffold(body: AccountClosureDialog()),
          };
          Future<Uint8List> pixels(TargetPlatform platform, Widget page) async {
            await tester.pumpWidget(const SizedBox.shrink());
            debugDefaultTargetPlatformOverride = platform;
            try {
              final key = GlobalKey();
              await tester.pumpWidget(
                RepaintBoundary(
                  key: key,
                  child: MaterialApp(
                    theme: gfThemeData(brightness, disableAnimations: true),
                    locale: const Locale('zh'),
                    localizationsDelegates:
                        AppLocalizations.localizationsDelegates,
                    supportedLocales: AppLocalizations.supportedLocales,
                    builder: (context, child) => MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                        textScaler: GfAppTextScaler(
                          system: TextScaler.linear(width == 320 ? 1.3 : 1),
                          baseline: GfAppTextScaler.baselineFor(
                            platform: platform,
                            shortestSide: width,
                          ),
                        ),
                      ),
                      child: child!,
                    ),
                    home: page,
                  ),
                ),
              );
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              expect(find.byType(EditableText), findsWidgets);
              return (await tester.runAsync(() async {
                final image =
                    await (key.currentContext!.findRenderObject()
                            as RenderRepaintBoundary)
                        .toImage();
                try {
                  final data = await image.toByteData(
                    format: ui.ImageByteFormat.rawRgba,
                  );
                  return data!.buffer.asUint8List();
                } finally {
                  image.dispose();
                }
              }))!;
            } finally {
              debugDefaultTargetPlatformOverride = null;
            }
          }

          for (final page in pages.entries) {
            final android = await pixels(TargetPlatform.android, page.value());
            final actual = await pixels(harmony!, page.value());
            expect(actual, orderedEquals(android), reason: page.key);
          }
        },
        skip: harmony == null,
      );
    }
  }
  testWidgets('nickname text and counter share the label vertical center', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await openEditor(
      tester,
      ProfileEditPage(
        user: user().copyWith(nickname: 'yzxoi'),
        onSave: (_) async {},
      ),
    );
    final field = find.byKey(const ValueKey('profile-nickname'));
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    final input = find.descendant(
      of: field,
      matching: find.byType(EditableText),
    );
    final labelY = tester.getCenter(find.text('Nickname')).dy;
    expect(tester.getCenter(input).dy, closeTo(labelY, 1));
    expect(tester.getCenter(find.text('5/64')).dy, closeTo(labelY, 1));
    await tester.enterText(field, '昵称👨‍👩‍👧‍👦');
    await tester.pump();
    expect(find.text('3/64'), findsOneWidget);
  });
  testWidgets(
    'links editor labels and single-line values share their vertical center',
    (tester) async {
      tester.view.physicalSize = const Size(393, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await openEditor(
        tester,
        ProfileEditPage(
          user: user().copyWith(websiteName: 'Campus'),
          onSave: (_) async {},
        ),
      );
      await openProfileLinks(tester);
      final l = AppLocalizations.of(
        tester.element(find.byKey(const Key('profile-links-done'))),
      );
      for (final entry in {
        'websiteName': l.settingsWebsiteName,
        'website': l.profileEditWebsiteUrl,
        'github': 'GitHub',
      }.entries) {
        final field = find.byKey(ValueKey('profile-${entry.key}'));
        await tester.ensureVisible(field);
        await tester.pumpAndSettle();
        final input = find.descendant(
          of: field,
          matching: find.byType(EditableText),
        );
        expect(
          tester.getCenter(input).dy,
          closeTo(
            tester
                .getCenter(
                  find
                      .byWidgetPredicate(
                        (w) => w is GfText && w.data == entry.value,
                      )
                      .last,
                )
                .dy,
            1,
          ),
          reason: entry.key,
        );
      }
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'valid long stored profile fields can be edited without truncation',
    (tester) async {
      final original = user().copyWith(
        bio: List.filled(500, '简').join(),
        signature: List.filled(255, '签').join(),
      );
      SettingsUserPayload? saved;
      await openEditor(
        tester,
        ProfileEditPage(
          user: original,
          onSave: (value) async {
            saved = value;
          },
        ),
      );
      final nickname = find.byKey(const ValueKey('profile-nickname'));
      await tester.ensureVisible(nickname);
      await tester.enterText(nickname, 'Updated nickname');
      final bio = find.byKey(const ValueKey('profile-bio'));
      await tester.ensureVisible(bio);
      await tester.enterText(bio, '新${List.filled(499, '简').join()}');
      await tester.pumpAndSettle();
      final signature = find.byKey(const ValueKey('profile-signature'));
      await tester.ensureVisible(signature);
      await tester.enterText(signature, '新${List.filled(254, '签').join()}');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile-save')));
      await tester.pumpAndSettle();
      expect(
        saved,
        isNotNull,
        reason: 'valid existing fields must not prevent saving another field',
      );
      expect(saved!.bio, '新${List.filled(499, '简').join()}');
      expect(saved!.signature, '新${List.filled(254, '签').join()}');
    },
  );

  for (final language in ['zh', 'en', 'ja', 'de']) {
    for (final brightness in Brightness.values) {
      testWidgets('profile and links fit 320px 200% $language $brightness', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await openEditor(
          tester,
          ProfileEditPage(user: user(), onSave: (_) async {}),
          scale: 2,
          locale: Locale(language),
          brightness: brightness,
        );
        expect(tester.takeException(), isNull);
        await openProfileLinks(tester);
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(ListView).last, const Offset(0, -1800));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('preset avatar is a retryable draft until Save', (tester) async {
    final writes = <String>[];
    var textWrites = 0;
    await openEditor(
      tester,
      ProfileEditPage(
        user: user(),
        onSave: (_) async {
          textWrites++;
        },
        onSavePresetAvatar: (path) async {
          writes.add(path);
          if (writes.length == 1) throw StateError('avatar unavailable');
        },
      ),
    );
    await tester.tap(find.byKey(const Key('profile-edit-avatar')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-sheet-avatar-preset')));
    await tester.pumpAndSettle();
    final l = AppLocalizations.of(
      tester.element(find.byKey(const Key('profile-preset-confirm'))),
    );
    await tester.tap(find.bySemanticsLabel('${l.settingsPresetAvatar} 2'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('profile-preset-confirm')));
    await tester.pumpAndSettle();
    expect(writes, isEmpty);
    expect(find.byKey(const Key('profile-preset-avatar')), findsOneWidget);
    await tester.tap(find.byKey(const Key('profile-save')));
    await tester.pumpAndSettle();
    expect(writes, ['/static/pic/2.webp']);
    expect(find.byKey(const Key('profile-save-error')), findsOneWidget);
    await tester.tap(find.byKey(const Key('profile-save')));
    await tester.pumpAndSettle();
    expect(writes, ['/static/pic/2.webp', '/static/pic/2.webp']);
    expect(textWrites, 0);
    expect(find.byType(ProfileEditPage), findsNothing);
  });

  testWidgets(
    'camera choice passes its source and stays local',
    (tester) async {
      final picked = <ProfileImageSource>[];
      final bytes = Uint8List.fromList(
        img.encodePng(img.Image(width: 4, height: 4)),
      );
      await openEditor(
        tester,
        ProfileEditPage(
          user: user(),
          onSave: (_) async {},
          onPickImage: (_, source) async {
            picked.add(source);
            return bytes;
          },
          onSaveAvatar: (_) async => fail('only selecting must not save'),
        ),
      );
      await tester.tap(find.byKey(const Key('profile-edit-avatar')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('profile-sheet-avatar-gallery')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('profile-sheet-avatar-camera')),
      );
      await tester.pumpAndSettle();
      expect(picked, [ProfileImageSource.camera]);
      expect(find.byKey(const Key('profile-local-avatar')), findsOneWidget);
    },
    variant: TargetPlatformVariant({
      TargetPlatform.android,
      ...TargetPlatform.values.where((platform) => platform.name == 'ohos'),
    }),
  );

  testWidgets(
    'profile waits for acknowledgement and prevents duplicate saves',
    (tester) async {
      final pending = Completer<void>();
      var attempts = 0;
      SettingsUserPayload? submitted;
      await openEditor(
        tester,
        ProfileEditPage(
          user: user(),
          onSave: (value) {
            attempts++;
            submitted = value;
            return pending.future;
          },
        ),
      );
      await tester.enterText(
        find.byKey(const ValueKey('profile-nickname')),
        'New name',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('profile-save')));
      await tester.pump();
      expect(attempts, 1);
      expect(find.byType(ProfileEditPage), findsOneWidget);
      await tester.tap(find.byKey(const Key('profile-save')));
      await tester.pump();
      expect(attempts, 1);
      expect(submitted?.nickname, 'New name');
      pending.complete();
      await tester.pumpAndSettle();
      expect(find.byType(ProfileEditPage), findsNothing);
    },
  );
  testWidgets('profile puts the centered avatar before a 5:1 cover card', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = const FakeViewPadding(top: 62);
    tester.view.padding = const FakeViewPadding(top: 62);
    addTearDown(tester.view.reset);
    await openEditor(
      tester,
      ProfileEditPage(user: user(), onSave: (_) async {}),
    );
    final coverSize = tester.getSize(
      find.byKey(const Key('profile-cover-preview')),
    );
    expect(coverSize.width, 393 - 32);
    expect(coverSize.height, closeTo(coverSize.width / 5, .1));
    final avatar = tester.getRect(find.byKey(const Key('profile-edit-avatar')));
    final cover = tester.getRect(
      find.byKey(const Key('profile-cover-preview')),
    );
    expect(avatar.bottom, lessThan(cover.top));
    expect(avatar.center.dx, closeTo(393 / 2, .1));
    final save = tester.getRect(find.byKey(const Key('profile-save')));
    expect(save.right, lessThanOrEqualTo(393 - 16));
    expect(tester.takeException(), isNull);
  });
  testWidgets('profile back preserves work unless discard is confirmed', (
    tester,
  ) async {
    await openEditor(
      tester,
      ProfileEditPage(user: user(), onSave: (_) async {}),
    );
    await tester.enterText(
      find.byKey(const ValueKey('profile-nickname')),
      'Unsaved name',
    );
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();
    final l = AppLocalizations.of(tester.element(find.byType(ProfileEditPage)));
    await tester.tap(find.text(l.settingsKeepEditing));
    await tester.pumpAndSettle();
    expect(find.text('Unsaved name'), findsOneWidget);
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.settingsDiscardChanges));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileEditPage), findsNothing);
  });
  testWidgets('profile photos preview locally and discard makes no writes', (
    tester,
  ) async {
    final bytes = Uint8List.fromList(
      img.encodePng(img.Image(width: 4, height: 4)),
    );
    var writes = 0;
    await openEditor(
      tester,
      ProfileEditPage(
        user: user(),
        onSave: (_) async {
          writes++;
        },
        onPickImage: (_, _) async => bytes,
        onSaveAvatar: (_) async {
          writes++;
          return '/new-avatar.webp';
        },
        onSaveCover: (_) async {
          writes++;
          return '/new-cover.webp';
        },
      ),
    );
    await chooseProfileImage(tester, cover: true);
    await chooseProfileImage(tester, cover: false);
    expect(find.byKey(const Key('profile-local-cover')), findsOneWidget);
    expect(find.byKey(const Key('profile-local-avatar')), findsOneWidget);
    expect(writes, 0);
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();
    final l = AppLocalizations.of(tester.element(find.byType(ProfileEditPage)));
    await tester.tap(find.text(l.settingsDiscardChanges));
    await tester.pumpAndSettle();
    expect(writes, 0);
    expect(find.byType(ProfileEditPage), findsNothing);
  });

  testWidgets(
    'partial profile save retains remaining image and resumes failed step',
    (tester) async {
      final bytes = Uint8List.fromList(
        img.encodePng(img.Image(width: 4, height: 4)),
      );
      var infos = 0, covers = 0, avatars = 0;
      final original = user().copyWith(
        externalInformation: {
          ...user().externalInformation,
          'future-provider': const ExternalLinkPayload(
            link: 'https://example.org/custom',
          ),
        },
      );
      SettingsUserPayload? saved;
      await openEditor(
        tester,
        ProfileEditPage(
          user: original,
          onSave: (updated) async {
            infos++;
            saved = updated;
          },
          onPickImage: (_, _) async => bytes,
          onSaveCover: (_) async {
            covers++;
            return '/saved-cover.webp';
          },
          onSaveAvatar: (_) async {
            avatars++;
            if (avatars == 1) {
              throw const ApiException(
                fallbackMessage: 'Avatar temporarily unavailable',
              );
            }
            return '/saved-avatar.webp';
          },
        ),
      );
      await tester.enterText(
        find.byKey(const ValueKey('profile-nickname')),
        'Edited profile',
      );
      await chooseProfileImage(tester, cover: true);
      await chooseProfileImage(tester, cover: false);
      await tester.tap(find.byKey(const Key('profile-save')));
      await tester.pumpAndSettle();
      expect((infos, covers, avatars), (1, 1, 1));
      expect(
        saved!.externalInformation['future-provider']!.link,
        'https://example.org/custom',
      );
      expect(find.byKey(const Key('profile-partial-save')), findsOneWidget);
      expect(find.byKey(const Key('profile-save-error')), findsOneWidget);
      expect(find.byKey(const Key('profile-local-avatar')), findsOneWidget);
      expect(find.text('Edited profile'), findsOneWidget);
      await tester.tap(find.byKey(const Key('profile-save')));
      await tester.pumpAndSettle();
      expect((infos, covers, avatars), (1, 1, 2));
      expect(find.byType(ProfileEditPage), findsNothing);
    },
  );

  testWidgets('removing the cover is staged until explicit save', (
    tester,
  ) async {
    final coverWrites = <Uint8List?>[];
    await openEditor(
      tester,
      ProfileEditPage(
        user: user().copyWith(
          profileCoverUrl: 'https://example.org/cover.webp',
        ),
        onSave: (_) async => fail('unchanged text should not be submitted'),
        onSaveCover: (bytes) async {
          coverWrites.add(bytes);
          return '';
        },
      ),
    );
    await tester.tap(find.byKey(const Key('profile-edit-cover')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-sheet-cover-remove')));
    await tester.pumpAndSettle();
    expect(coverWrites, isEmpty);
    expect(find.byKey(const Key('profile-remove-cover')), findsNothing);
    await tester.tap(find.byKey(const Key('profile-save')));
    await tester.pumpAndSettle();
    expect(coverWrites, [null]);
    expect(find.byType(ProfileEditPage), findsNothing);
  });

  testWidgets('invalid profile links block every save and preserve input', (
    tester,
  ) async {
    var writes = 0;
    await openEditor(
      tester,
      ProfileEditPage(
        user: user(),
        onSave: (_) async {
          writes++;
        },
      ),
    );
    await openProfileLinks(tester);
    final website = find.byKey(const ValueKey('profile-website'));
    await tester.ensureVisible(website);
    await tester.enterText(website, 'javascript:alert(1)');
    await tester.pump();
    await tester.tap(find.byKey(const Key('profile-links-done')));
    await tester.pumpAndSettle();
    expect(writes, 0);
    expect(
      tester.widget<TextFormField>(website).controller!.text,
      'javascript:alert(1)',
    );
    final l = AppLocalizations.of(tester.element(website));
    expect(find.text(l.settingsInvalidLink), findsOneWidget);
    expect(find.byKey(const Key('profile-links-done')), findsOneWidget);
  });

  testWidgets(
    'failed profile text save retains image drafts and performs no image write',
    (tester) async {
      final bytes = Uint8List.fromList(
        img.encodePng(img.Image(width: 4, height: 4)),
      );
      var images = 0;
      await openEditor(
        tester,
        ProfileEditPage(
          user: user(),
          onSave: (_) async => throw const ApiException(
            fallbackMessage: 'Unable to save profile',
          ),
          onPickImage: (_, _) async => bytes,
          onSaveAvatar: (_) async {
            images++;
            return '/avatar.webp';
          },
        ),
      );
      await tester.enterText(
        find.byKey(const ValueKey('profile-nickname')),
        'Preserved name',
      );
      await chooseProfileImage(tester, cover: false);
      await tester.tap(find.byKey(const Key('profile-save')));
      await tester.pumpAndSettle();
      expect(images, 0);
      expect(find.text('Preserved name'), findsOneWidget);
      expect(find.byKey(const Key('profile-local-avatar')), findsOneWidget);
      expect(find.byKey(const Key('profile-save-error')), findsOneWidget);
    },
  );

  testWidgets('account editor reload after a session switch is swallowed', (
    tester,
  ) async {
    await openEditor(
      tester,
      ProfileEditPage(
        user: user(),
        onSave: (_) async {},
        onEditUsername: () async {},
        onReloadUser: () async => throw const UnauthorizedException(),
      ),
    );
    await tester.tap(find.byKey(const Key('profile-username')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(ProfileEditPage), findsOneWidget);
  });

  testWidgets('password validation and server failure retain both fields', (
    tester,
  ) async {
    var attempts = 0;
    await openEditor(
      tester,
      PasswordEditPage(
        onSave: (_, _) async {
          attempts++;
          throw StateError('offline');
        },
      ),
    );
    final fields = tester
        .widgetList<TextField>(find.byType(TextField))
        .toList();
    final semantics = tester.ensureSemantics();
    try {
      await tester.pump();
      for (final (key, label) in [
        ('settings-old-password', 'Current password'),
        ('settings-new-password', 'New password'),
      ]) {
        expect(
          tester.getSemantics(find.byKey(ValueKey(key))).label,
          contains(label),
        );
      }
    } finally {
      semantics.dispose();
    }
    expect(fields.first.autofillHints, contains(AutofillHints.password));
    expect(fields.last.autofillHints, contains(AutofillHints.newPassword));
    for (final field in fields) {
      expect(field.autocorrect, isFalse);
      expect(field.enableSuggestions, isFalse);
      expect(field.obscureText, isTrue);
    }
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(attempts, 0);
    expect(find.byType(PasswordEditPage), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('settings-old-password')),
      'old password',
    );
    await tester.enterText(
      find.byKey(const Key('settings-new-password')),
      'new password',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(attempts, 1);
    expect(find.byKey(const Key('password-save-error')), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('settings-old-password')))
          .controller
          ?.text,
      'old password',
    );
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('settings-new-password')))
          .controller
          ?.text,
      'new password',
    );
  });
  testWidgets('profile editor fits a narrow window with enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openEditor(
      tester,
      ProfileEditPage(user: user(), onSave: (_) async {}),
      scale: 2,
    );
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView), const Offset(0, -1500));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets('account closure stays explicit and fits enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openEditor(tester, const AccountClosureDialog(), scale: 2);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.autofillHints, contains(AutofillHints.password));
    expect(field.obscureText, isTrue);
    expect(field.enableSuggestions, isFalse);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), ' secret ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.byType(AccountClosureDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('session labels never expose an unrecognized user agent', (
    tester,
  ) async {
    await openEditor(tester, const Scaffold());
    final l = AppLocalizations.of(tester.element(find.byType(Scaffold).last));
    expect(
      sessionDeviceLabel(
        'Mozilla/5.0 (iPhone; CPU iPhone OS 26) Safari/605.1',
        l,
        isCurrent: false,
      ),
      'iPhone · Safari',
    );
    expect(
      sessionDeviceLabel(
        'Dart/3.12 some long private diagnostic',
        l,
        isCurrent: true,
      ),
      l.settingsDeviceCurrent,
    );
    expect(
      sessionDeviceLabel('unknown client', l, isCurrent: false),
      l.settingsDeviceUnknown,
    );
  });

  testWidgets(
    'profile url and text fields stay plain text fields (issue #1111)',
    (tester) async {
      // enableSuggestions:false 会被 Flutter Android 引擎映射为密码类
      // inputType,ColorOS 据此强制安全键盘并禁用粘贴;资料页没有密码字段,
      // 所有输入框(网址/社交链接/昵称/简介/签名)都必须保持默认。
      await openEditor(
        tester,
        ProfileEditPage(user: user(), onSave: (_) async {}),
      );

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('profile-bio')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      for (final type in [
        TextInputType.text,
        // 昵称/简介/签名等 lines>1 的字段是 multiline,必须一并锁定。
        TextInputType.multiline,
      ]) {
        final fields = find.byWidgetPredicate(
          (w) => w is TextField && w.keyboardType == type,
        );
        expect(fields, findsWidgets);
        for (final element in fields.evaluate()) {
          expect(
            (element.widget as TextField).enableSuggestions,
            isTrue,
            reason: 'keyboardType=$type must not carry the password marking',
          );
        }
      }
      await openProfileLinks(tester);
      final urlFields = find.byWidgetPredicate(
        (w) => w is TextField && w.keyboardType == TextInputType.url,
      );
      expect(urlFields, findsWidgets);
      for (final element in urlFields.evaluate()) {
        expect((element.widget as TextField).enableSuggestions, isTrue);
      }
    },
  );
}
