import 'dart:convert';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import 'providers.dart';

String rewardLevelLabel(AppLocalizations l, int level) => switch (level) {
  1 => l.rewardsTea1,
  2 => l.rewardsTea2,
  3 => l.rewardsTea3,
  4 => l.rewardsTea4,
  5 => l.rewardsTea5,
  6 => l.rewardsTea6,
  _ => l.rewardsTea0,
};

String? frameLabel(AppLocalizations l, String code) => switch (code) {
  'frame_basic' => l.rewardsBasic,
  'frame_advanced' => l.rewardsAdvanced,
  'frame_sponsor' => l.rewardsSupporter,
  _ => null,
};

String _entry(AppLocalizations l, String kind) => switch (kind) {
  'registration' => l.rewardsRegistration,
  'check_in' => l.rewardsCheckIn,
  'topic' => l.rewardsTopic,
  'reply' => l.rewardsReply,
  'course' => l.rewardsCourse,
  'wiki' => l.rewardsWiki,
  'report' => l.rewardsReport,
  'opening' => l.rewardsOpening,
  'compensation' => l.rewardsCompensation,
  'heat' => l.rewardsHeat,
  'heat_share' => l.rewardsHeatShare,
  'purchase' => l.rewardsPurchase,
  'refund' => l.rewardsRefund,
  'withdraw' => l.rewardsWithdraw,
  _ => l.rewardsAdjustment,
};

String _outcome(AppLocalizations l, String status) => switch (status) {
  'delivered' => l.rewardsDelivered,
  'booked' => l.rewardsBooked,
  'declined' => l.rewardsDeclined,
  'refunded' => l.rewardsRefunded,
  _ => l.rewardsPending,
};

String _requestId() {
  final random = Random.secure();
  return base64UrlEncode(List.generate(18, (_) => random.nextInt(256)));
}

// Keep unresolved requests in this login only. Tapping retry or opening the
// same topic again must not buy a second promotion after a lost receipt.
typedef _Attempt = ({int amount, String key});
final _pending = Provider<Map<(int, int), _Attempt>>((ref) {
  ref.watch(offlineCacheEpochProvider);
  return {};
});

class RewardsPanel extends ConsumerStatefulWidget {
  const RewardsPanel({
    super.key,
    required this.owner,
    required this.onDelivered,
  });
  final int owner;
  final Future<void> Function() onDelivered;
  @override
  ConsumerState<RewardsPanel> createState() => _RewardsPanelState();
}

class _RewardsPanelState extends ConsumerState<RewardsPanel> {
  late final int epoch;
  RewardWallet? _wallet;
  RewardProduct? _selected;
  String? _key, _message;
  bool _busy = false, _error = false;
  bool get _current =>
      mounted &&
      epoch == ref.read(offlineCacheEpochProvider) &&
      widget.owner == ref.read(rewardAccessProvider)?.owner;
  @override
  void initState() {
    super.initState();
    epoch = ref.read(offlineCacheEpochProvider);
    _refresh();
  }

  Future<void> _refresh() async {
    if (!_current) return;
    setState(() {
      _busy = true;
      _error = false;
    });
    try {
      final result = await ref.read(userRepositoryProvider).getRewards();
      if (_current) setState(() => _wallet = result);
    } catch (_) {
      if (_current) setState(() => _error = true);
    } finally {
      if (_current) setState(() => _busy = false);
    }
  }

  Future<void> _buy() async {
    final item = _selected;
    if (!_current || item == null || _busy || item.grantOnly) return;
    setState(() {
      _busy = true;
      _error = false;
    });
    try {
      final result = await ref
          .read(userRepositoryProvider)
          .orderFrame(item.sku, _key ??= _requestId());
      if (!_current) return;
      setState(() {
        _selected = null;
        _key = null;
        _message = result.status;
      });
      if (result.status == 'delivered') await widget.onDelivered();
      if (_current) await _refresh();
    } catch (_) {
      if (_current) setState(() => _error = true);
    } finally {
      if (_current) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final access = ref.watch(rewardAccessProvider);
    if (ref.watch(offlineCacheEpochProvider) != epoch ||
        access?.owner != widget.owner) {
      return const SizedBox.shrink();
    }
    final l = AppLocalizations.of(context);
    final c = GfTheme.colorsOf(context);
    final font = GfTheme.typographyOf(context);
    final w = _wallet;
    final choice = _selected;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: GfText(l.rewardsTitle, style: font.title3)),
              GfButton(
                label: l.rewardsRefresh,
                variant: GfButtonVariant.ghost,
                size: GfButtonSize.small,
                onPressed: _busy || choice != null ? null : _refresh,
              ),
            ],
          ),
          if (_busy && w == null) const LinearProgressIndicator(),
          if (w != null && !w.eligible) GfText(l.rewardsInactive),
          if (w != null && w.eligible) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.primary.withValues(alpha: .07),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 12,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      GfText(
                        'Lv.${w.level} · ${rewardLevelLabel(l, w.level)}',
                        style: font.title3.copyWith(color: c.primary),
                      ),
                      GfText(l.rewardsToday(w.todayXp)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                    value: w.nextLevel > w.levelFloor
                        ? ((w.experience - w.levelFloor) /
                                  (w.nextLevel - w.levelFloor))
                              .clamp(0, 1)
                              .toDouble()
                        : 1,
                    semanticsLabel: l.rewardsLevel,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 8,
                    children: [
                      GfText('${w.experience} XP'),
                      GfText(
                        w.nextLevel == 0
                            ? l.rewardsMax
                            : l.rewardsNext(w.nextLevel - w.experience),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  GfText(
                    l.rewardsLimits(w.planLimit, w.stickerLimit),
                    style: font.caption.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: GfText(l.rewardsWallet)),
                GfText('${w.balance}', style: font.title3),
              ],
            ),
            if (w.paused) GfText(l.rewardsPaused),
            const SizedBox(height: 8),
            GfText(l.rewardsFrames, style: font.title3),
            for (final item in w.products)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          GfText(frameLabel(l, item.sku) ?? item.sku),
                          GfText(
                            item.grantOnly
                                ? l.rewardsGrantOnly
                                : l.rewardsAmount(item.price),
                            style: font.caption.copyWith(
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (!item.available || item.owned || item.pending)
                      Flexible(
                        child: GfText(
                          !item.available
                              ? l.rewardsUnavailable
                              : item.pending
                              ? l.rewardsPending
                              : l.rewardsOwned,
                        ),
                      )
                    else if (!item.grantOnly)
                      GfButton(
                        key: Key('buy-${item.sku}'),
                        label: l.rewardsBuy,
                        size: GfButtonSize.small,
                        variant: GfButtonVariant.secondary,
                        onPressed:
                            _busy ||
                                choice != null ||
                                w.paused ||
                                item.price > w.balance
                            ? null
                            : () => setState(() {
                                _selected = item;
                                _message = null;
                                _error = false;
                              }),
                      ),
                  ],
                ),
              ),
            if (choice != null) ...[
              GfText(
                l.rewardsPurchaseQuestion(
                  choice.price,
                  frameLabel(l, choice.sku) ?? choice.sku,
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  GfButton(
                    key: const Key('rewards-confirm'),
                    label: _error ? l.rewardsRetry : l.rewardsConfirm,
                    loading: _busy,
                    onPressed: _busy ? null : _buy,
                  ),
                  GfButton(
                    label: l.rewardsCancel,
                    variant: GfButtonVariant.secondary,
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            _selected = null;
                            _key = null;
                            _error = false;
                          }),
                  ),
                ],
              ),
            ],
            if (_message != null)
              Semantics(
                liveRegion: true,
                child: GfText(
                  _outcome(l, _message!),
                  style: font.body.copyWith(color: c.primary),
                ),
              ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: GfText(l.rewardsRecent),
              children: [
                if (w.movements.isEmpty) GfText(l.rewardsEmpty),
                for (final row in w.movements)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        GfText(
                          row.day,
                          style: font.caption.copyWith(color: c.textSecondary),
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: GfText(_entry(l, row.kind))),
                        GfText('${row.delta > 0 ? '+' : ''}${row.delta}'),
                      ],
                    ),
                  ),
              ],
            ),
          ],
          if (_error)
            Semantics(
              liveRegion: true,
              child: GfText(
                choice != null ? l.rewardsUncertain : l.rewardsLoadFailed,
                style: font.body.copyWith(color: c.error),
              ),
            ),
        ],
      ),
    );
  }
}

class TopicHeat extends ConsumerStatefulWidget {
  const TopicHeat({super.key, required this.topicId, required this.owner});
  final int topicId, owner;
  @override
  ConsumerState<TopicHeat> createState() => _TopicHeatState();
}

class _TopicHeatState extends ConsumerState<TopicHeat> {
  late final int _epoch;
  bool _open = false, _busy = false, _failed = false;
  int _amount = 10;
  int? _balance;
  String? _message;
  bool get _current =>
      mounted &&
      _epoch == ref.read(offlineCacheEpochProvider) &&
      widget.owner == ref.read(rewardAccessProvider)?.owner;
  (int, int) get _scope => (widget.owner, widget.topicId);
  @override
  void initState() {
    super.initState();
    _epoch = ref.read(offlineCacheEpochProvider);
  }

  Future<void> _show() async {
    if (!_current || _busy) return;
    final attempt = ref.read(_pending)[_scope];
    setState(() {
      _open = true;
      _busy = true;
      _balance = null;
      _message = null;
      _amount = attempt?.amount ?? 10;
      _failed = false;
    });
    try {
      final result = await ref.read(userRepositoryProvider).getRewards();
      if (!_current) return;
      setState(() {
        if (!result.eligible) {
          _message = 'inactive';
        } else if (result.paused) {
          _message = 'paused';
        } else {
          _balance = result.balance;
          _failed = attempt != null;
        }
      });
    } catch (_) {
      if (_current) setState(() => _message = 'error');
    } finally {
      if (_current) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (!_current || _busy || _balance == null) return;
    final attempts = ref.read(_pending);
    final intent = attempts[_scope] ??= (amount: _amount, key: _requestId());
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final result = await ref
          .read(userRepositoryProvider)
          .heatTopic(widget.topicId, intent.amount, intent.key);
      if (!_current) return;
      attempts.remove(_scope);
      setState(() {
        _open = false;
        _message = result.status;
      });
    } catch (_) {
      if (_current) setState(() => _failed = true);
    } finally {
      if (_current) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(rewardAccessProvider)?.owner != widget.owner ||
        ref.watch(offlineCacheEpochProvider) != _epoch) {
      return const SizedBox.shrink();
    }
    final l = AppLocalizations.of(context);
    final balance = _balance;
    final locked = ref.read(_pending).containsKey(_scope);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GfButton(
            key: const Key('topic-heat'),
            label: _open ? l.rewardsCancel : l.rewardsHeat,
            variant: GfButtonVariant.tonal,
            size: GfButtonSize.small,
            onPressed: _busy
                ? null
                : _open
                ? () => setState(() {
                    _open = false;
                    _message = null;
                  })
                : _show,
          ),
          if (_open) ...[
            GfText(
              l.rewardsHeatInfo,
              style: GfTheme.typographyOf(context).caption,
            ),
            if (_busy) const LinearProgressIndicator(),
            if (balance != null) ...[
              GfText('${l.rewardsWallet}  $balance'),
              Wrap(
                spacing: 6,
                children: [
                  for (final n in [10, 50, 100])
                    GfButton(
                      key: Key('heat-$n'),
                      label: l.rewardsAmount(n),
                      size: GfButtonSize.small,
                      variant: n == _amount
                          ? GfButtonVariant.primary
                          : GfButtonVariant.secondary,
                      onPressed: _busy || locked || balance < n
                          ? null
                          : () => setState(() => _amount = n),
                    ),
                ],
              ),
              GfText(
                !locked && balance < _amount
                    ? l.rewardsDeclined
                    : l.rewardsHeatQuestion(_amount),
              ),
              if (_failed) GfText(l.rewardsUncertain),
              GfButton(
                key: const Key('heat-confirm'),
                label: locked ? l.rewardsRetry : l.rewardsConfirm,
                onPressed: _busy || (!locked && balance < _amount)
                    ? null
                    : _submit,
              ),
            ],
          ],
          if (_message != null)
            Semantics(
              liveRegion: true,
              child: GfText(switch (_message) {
                'error' => l.rewardsLoadFailed,
                'inactive' => l.rewardsInactive,
                'paused' => l.rewardsPaused,
                _ => _outcome(l, _message!),
              }),
            ),
        ],
      ),
    );
  }
}
