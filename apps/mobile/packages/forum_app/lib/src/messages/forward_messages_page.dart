import '../widgets/user_decoration.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import '../asset_url.dart';
import '../providers.dart';
import '../server_messages.dart';
import 'chat_forwarding.dart';

/// Existing conversations and suggested contacts share the new-chat directory.
/// Selection is local; only the explicit send button creates a delivery batch.
class ForwardMessagesPage extends ConsumerStatefulWidget {
  const ForwardMessagesPage({
    super.key,
    required this.convId,
    required this.messageIds,
    required this.ownerEpoch,
  });
  final int convId;
  final int ownerEpoch;
  final List<int> messageIds;
  @override
  ConsumerState<ForwardMessagesPage> createState() =>
      _ForwardMessagesPageState();
}

class _ForwardMessagesPageState extends ConsumerState<ForwardMessagesPage> {
  late final int _epoch = widget.ownerEpoch;
  List<UserConnectionPayload>? _users;
  Object? _error;
  final _selected = <int>{};
  String _query = '';
  late bool _merged = widget.messageIds.length > 10;
  bool get _current => mounted && _epoch == ref.read(offlineCacheEpochProvider);
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_current) return;
    setState(() => _error = null);
    try {
      final page = await ref.read(pageRepositoryProvider).fetch('/messages');
      final props = parsePageProps<MessagesPageProps>(page);
      if (props == null) throw const FormatException('missing messages page');
      final users = <int, UserConnectionPayload>{
        for (final user in props.suggestedUsers) user.id: user,
        for (final conv in props.conversations)
          conv.peerId: UserConnectionPayload(
            id: conv.peerId,
            username: conv.peerUsername,
            nickname: conv.peerNickname ?? '',
            avatarUrl: conv.peerAvatar,
            bio: '',
            url: conv.peerUrl,
          ),
      }..remove(page.layout.viewer.id);
      if (_current) {
        setState(
          () => _users = users.values
              .where((u) => u.id > 0 && !u.isSelf)
              .toList(),
        );
      }
    } catch (error) {
      if (_current) setState(() => _error = error);
    }
  }

  Future<void> _send(ChatForwarding controller) async {
    if (!_current || controller.busy) return;
    if (!controller.unfinished) {
      controller.create(
        messageIds: widget.messageIds,
        merged: _merged,
        recipients: _users!.where((u) => _selected.contains(u.id)).toList(),
      );
    }
    await controller.send();
    if (!mounted || !_current) return;
    if (controller.batch?.complete ?? false) {
      showGfToast(context, AppLocalizations.of(context).messageForwardSuccess);
      Navigator.of(context).pop();
    }
  }

  Future<void> _discard(ChatForwarding controller) async {
    final l10n = AppLocalizations.of(context);
    final discard = await showGfAlertDialog<bool>(
      context,
      builder: (context) => GfAlertDialog(
        title: GfText(l10n.messageForwardCancelRemaining),
        content: GfText(l10n.messageForwardAbandonNotice),
        actions: [
          GfDialogAction(
            onPressed: () => Navigator.pop(context, false),
            child: GfText(l10n.commonCancel),
          ),
          GfDialogAction(
            destructive: true,
            onPressed: () => Navigator.pop(context, true),
            child: GfText(l10n.commonConfirm),
          ),
        ],
      ),
    );
    if (discard == true && mounted && _current) {
      controller.discard();
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(offlineCacheEpochProvider) != _epoch) {
      return const SizedBox.shrink();
    }
    final controller = ref.watch(chatForwardingProvider(widget.convId));
    final batch = controller.unfinished ? controller.batch : null;
    final l10n = AppLocalizations.of(context);
    final users = _users
        ?.where(
          (u) => '${u.nickname} ${u.username}'.toLowerCase().contains(
            _query.toLowerCase(),
          ),
        )
        .toList();
    return PopScope(
      canPop: !controller.busy,
      child: GfGlassGroup(
        child: Scaffold(
          appBar: GfAppBar(
            style: GfAppBarStyle.floatingGlass,
            title: GfText(l10n.messageForwardTitle),
          ),
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            GfText(
                              l10n.messageForwardCount(
                                batch?.messageIds.length ??
                                    widget.messageIds.length,
                              ),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            GfText(l10n.messageForwardExplanation),
                            if (widget.messageIds.length > 10 && batch == null)
                              GfText(l10n.messageForwardIndividualLimit),
                            if (batch == null) ...[
                              const SizedBox(height: 12),
                              if (widget.messageIds.length <= 10)
                                GfGlassSegmentedControl<bool>(
                                  segments: <GfGlassSegment<bool>>[
                                    GfGlassSegment<bool>(
                                      value: false,
                                      label: l10n.messageForwardIndividual,
                                    ),
                                    GfGlassSegment<bool>(
                                      value: true,
                                      label: l10n.messageForwardMerged,
                                    ),
                                  ],
                                  selected: _merged,
                                  onSelected: (bool value) =>
                                      setState(() => _merged = value),
                                )
                              else
                                SegmentedButton<bool>(
                                  segments: [
                                    ButtonSegment(
                                      value: false,
                                      enabled: false,
                                      label: GfText(
                                        l10n.messageForwardIndividual,
                                      ),
                                    ),
                                    ButtonSegment(
                                      value: true,
                                      label: GfText(l10n.messageForwardMerged),
                                    ),
                                  ],
                                  selected: {_merged},
                                  onSelectionChanged: (value) =>
                                      setState(() => _merged = value.single),
                                ),
                              const SizedBox(height: 12),
                              GfGlassSearchPill(
                                hintText: l10n.messageForwardSearch,
                                clearLabel: l10n.courseCopyClearSearch,
                                onChanged: (value) =>
                                    setState(() => _query = value),
                              ),
                            ] else
                              GfText(
                                batch.merged
                                    ? l10n.messageForwardMerged
                                    : l10n.messageForwardIndividual,
                              ),
                          ],
                        ),
                      ),
                    batch != null
                        ? Column(
                            children: [
                              for (final recipient in batch.recipients)
                                ListTile(
                                  leading: GfAvatar(
                                    frameColors: decorationColors(
                                      context,
                                      recipient.user.decoration?.avatarFrame,
                                    ),
                                    frameAssetUrl: decorationFrameAssetUrl(
                                      recipient.user.decoration?.avatarFrame,
                                    ),
                                    frameScale:
                                        (recipient.user.decoration?.avatarFrame)
                                            ?.assetScale ??
                                        1.25,
                                    src: resolveApiAssetUrl(
                                      recipient.user.avatarUrl,
                                    ),
                                    size: 40,
                                  ),
                                  title: GfDecoratedName(
                                    recipient.user.nickname.isEmpty
                                        ? recipient.user.username
                                        : recipient.user.nickname,
                                    colors: decorationColors(
                                      context,
                                      recipient.user.decoration?.nicknameStyle,
                                    ),
                                  ),
                                  subtitle: GfText(switch (recipient.state) {
                                    ForwardDeliveryState.pending =>
                                      l10n.messageForwardPending,
                                    ForwardDeliveryState.sending =>
                                      l10n.messageForwardSending,
                                    ForwardDeliveryState.sent =>
                                      l10n.messageForwardSuccess,
                                    ForwardDeliveryState.failed =>
                                      resolveErrorMessage(
                                        l10n,
                                        recipient.error!,
                                      ),
                                  }),
                                  trailing:
                                      recipient.state ==
                                          ForwardDeliveryState.sent
                                      ? GfSymbol(
                                          'circle-check',
                                          size: GfIconSize.md,
                                          color: GfTheme.colorsOf(
                                            context,
                                          ).success,
                                        )
                                      : recipient.state ==
                                            ForwardDeliveryState.sending
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : null,
                                ),
                            ],
                          )
                        : _error != null
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GfText(resolveErrorMessage(l10n, _error!)),
                                TextButton(
                                  onPressed: _load,
                                  child: GfText(l10n.commonRetry),
                                ),
                              ],
                            ),
                          )
                        : users == null
                        ? const Center(child: CircularProgressIndicator())
                        : users.isEmpty
                        ? Center(
                            child: GfText(l10n.messageForwardEmptyRecipients),
                          )
                        : Column(
                            children: users.map((user) {
                              return CheckboxListTile(
                                checkboxShape: const CircleBorder(),
                                secondary: GfAvatar(
                                  frameColors: decorationColors(
                                    context,
                                    user.decoration?.avatarFrame,
                                  ),
                                  frameAssetUrl: decorationFrameAssetUrl(
                                    user.decoration?.avatarFrame,
                                  ),
                                  frameScale:
                                      (user.decoration?.avatarFrame)
                                          ?.assetScale ??
                                      1.25,
                                  src: resolveApiAssetUrl(user.avatarUrl),
                                  size: 40,
                                ),
                                title: GfDecoratedName(
                                  user.nickname.isEmpty
                                      ? user.username
                                      : user.nickname,
                                  colors: decorationColors(
                                    context,
                                    user.decoration?.nicknameStyle,
                                  ),
                                ),
                                subtitle: GfText('@${user.username}'),
                                value: _selected.contains(user.id),
                                onChanged: (selected) {
                                  if (selected == true &&
                                      _selected.length >= 10) {
                                    showGfToast(
                                      context,
                                      l10n.messageForwardRecipientLimit(10),
                                    );
                                    return;
                                  }
                                  setState(() {
                                    if (selected == true) {
                                      _selected.add(user.id);
                                    } else {
                                      _selected.remove(user.id);
                                    }
                                  });
                                },
                              );
                            }).toList(),
                          ),
                  ],
                ),
              ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: GfGlassSurface.regular(
                    key: const ValueKey<String>('forward-bottom-glass-bar'),
                    shape: GfGlassShape.superellipse,
                    borderRadius: BorderRadius.circular(GfRadius.xl),
                    elevation: true,
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilledButton(
                          onPressed:
                              controller.busy ||
                                  (batch == null && _selected.isEmpty)
                              ? null
                              : () => _send(controller),
                          child: GfText(
                            controller.busy
                                ? l10n.messageForwardSending
                                : batch != null
                                ? l10n.messageForwardRetry
                                : '${l10n.messageForwardConfirm} · ${l10n.messageForwardTargets(_selected.length)}',
                          ),
                        ),
                        if (batch != null && !controller.busy)
                          TextButton(
                            onPressed: () => _discard(controller),
                            child: GfText(l10n.messageForwardCancelRemaining),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
