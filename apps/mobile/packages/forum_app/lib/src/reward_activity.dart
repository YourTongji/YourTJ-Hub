import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

final rewardActivityProvider = Provider.autoDispose<void>((ref) {
  final owner = ref.watch(rewardAccessProvider.select((a) => a?.owner));
  if (owner == null) return;
  final repo = ref.watch(userRepositoryProvider);
  final observer = _ActiveUse(
    () async => (await repo.rewardActivity()).status == 'complete',
  );
  ref.onDispose(observer.dispose);
  observer.start();
});

/// No clock or duration is sent. Hub measures foreground observations across
/// sessions and stops at the first complete Shanghai minute of use per day.
class _ActiveUse extends WidgetsBindingObserver {
  _ActiveUse(this.observe);
  final Future<bool> Function() observe;
  Timer? _timer;
  bool _busy = false;
  int? _done;
  void start() {
    WidgetsBinding.instance.addObserver(this);
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      didChangeAppLifecycleState(AppLifecycleState.resumed);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _timer?.cancel();
    _timer = null;
    if (state == AppLifecycleState.resumed) {
      _timer = Timer.periodic(const Duration(seconds: 15), (_) => _poll());
      unawaited(_poll());
    }
  }

  Future<void> _poll() async {
    final now = DateTime.now().toUtc().add(const Duration(hours: 8));
    final day = now.year * 10000 + now.month * 100 + now.day;
    if (_busy || day == _done || _timer == null) return;
    _busy = true;
    try {
      if (await observe()) _done = day;
    } catch (_) {
      // Optional foreground observations should never interrupt normal use.
    } finally {
      _busy = false;
    }
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
    WidgetsBinding.instance.removeObserver(this);
  }
}
