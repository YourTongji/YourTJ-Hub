import 'dart:convert';
import 'dart:io';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/pages/settings/decoration_page.dart';
import 'package:forum_app/src/rewards.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/reward_activity.dart';
import 'package:ui_kit/ui_kit.dart';
import 'pages_smoke_test.dart' show MemoryTokenStorage;

class _Users extends UserRepository {
  _Users() : super(GfApiClient(dio: Dio(), tokenStorage: MemoryTokenStorage()));
  final purchases = <String>[];
  final heat = <String>[];
  int observations = 0;
  bool owns = false;
  @override
  Future<RewardWallet> getRewards() async {
    final file = File(
      '../../../../packages/api-contract/fixtures/rewards-wallet.json',
    );
    final data =
        jsonDecode(file.readAsStringSync())['result'] as Map<String, dynamic>;
    data['balance'] = owns ? 250 : 350;
    data['products'][0]['owned'] = owns;
    return RewardWallet.fromJson(data);
  }

  @override
  Future<DecorationState> getDecorations() async => DecorationState(
    catalog: const [
      DecorationStyle(
        code: 'frame_basic',
        name: 'Basic',
        kind: 'avatarFrame',
        lightColors: ['#157F72'],
        darkColors: ['#86EFAC'],
      ),
    ],
    ownedCodes: owns ? ['frame_basic'] : [],
    avatarFrame: '',
    nicknameStyle: '',
  );
  @override
  Future<RewardReceipt> orderFrame(String sku, String requestId) async {
    purchases.add(requestId);
    if (purchases.length == 1) throw Exception('ambiguous');
    owns = true;
    return const RewardReceipt('delivered');
  }

  @override
  Future<RewardReceipt> heatTopic(
    int topicId,
    int amount,
    String requestId,
  ) async {
    heat.add('$topicId:$amount:$requestId');
    if (heat.length == 1) throw Exception('ambiguous');
    return const RewardReceipt('booked');
  }

  @override
  Future<RewardReceipt> rewardActivity() async {
    observations++;
    return const RewardReceipt('complete');
  }
}

void main() {
  late ProviderContainer container;
  late _Users repo;
  setUp(() {
    repo = _Users();
    container = ProviderContainer(
      overrides: [
        userRepositoryProvider.overrideWithValue(repo),
        rewardAccessProvider.overrideWith((ref) {
          ref.watch(offlineCacheEpochProvider);
          return const RewardAccess(7, 11);
        }),
      ],
    );
  });
  tearDown(() => container.dispose());
  Future<void> show(WidgetTester tester, Widget body) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: body,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String key) async {
    final element = find.byKey(Key(key));
    await t.ensureVisible(element);
    await t.pumpAndSettle();
    await t.tap(element);
    await t.pumpAndSettle();
  }

  testWidgets('wallet, scoped purchase retry and logout fence', (tester) async {
    await show(tester, const DecorationPage(name: 'A'));
    expect(find.byKey(const Key('buy-frame_sponsor')), findsNothing);
    expect(find.text('350'), findsOneWidget);
    await tap(tester, 'buy-frame_basic');
    expect(repo.purchases, isEmpty);
    await tap(tester, 'rewards-confirm');
    await tap(tester, 'rewards-confirm');
    expect(repo.purchases, hasLength(2));
    expect(repo.purchases.toSet(), hasLength(1));
    expect(find.text('250'), findsOneWidget);
    expect(find.byKey(const Key('buy-frame_basic')), findsNothing);
    container.read(offlineCacheEpochProvider.notifier).invalidate();
    await tester.pumpAndSettle();
    expect(find.text('250'), findsNothing);
  });
  testWidgets('promote with explicit spend and stable request key', (
    tester,
  ) async {
    await show(
      tester,
      const Scaffold(
        body: SingleChildScrollView(child: TopicHeat(topicId: 17, owner: 7)),
      ),
    );
    await tap(tester, 'topic-heat');
    await tap(tester, 'heat-50');
    expect(repo.heat, isEmpty);
    await tap(tester, 'heat-confirm');
    await tap(tester, 'heat-confirm');
    expect(repo.heat, hasLength(2));
    expect(repo.heat.toSet(), hasLength(1));
    expect(repo.heat.first, startsWith('17:50:'));
    expect(find.text('Topic promoted'), findsOneWidget);
  });
  testWidgets(
    'background never counts as usage and completed days stop sending',
    (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      final sub = container.listen(rewardActivityProvider, (_, _) {});
      addTearDown(sub.close);
      await tester.pump(const Duration(seconds: 20));
      expect(repo.observations, 0);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 31));
      expect(repo.observations, 1);
      sub.close();
      await tester.pump();
      await tester.pump(const Duration(seconds: 16));
      expect(repo.observations, 1);
    },
  );
}
