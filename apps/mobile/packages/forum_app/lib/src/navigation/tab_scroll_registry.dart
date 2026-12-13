import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../l10n/app_localizations.dart';

/// Stable destinations owned by the persistent mobile shell.
enum GfShellDestination { home, campus, notifications, messages }

/// The compact bottom bar is icon-only: labels added height without helping
/// recognition of four familiar glyphs. Names stay available to screen
/// readers and in the held preview. Shared by the bar and the inset math.
const bool shellNavigationShowsLabels = false;

extension GfShellDestinationPresentation on GfShellDestination {
  String get symbol => switch (this) {
    GfShellDestination.home => 'house',
    GfShellDestination.campus => 'graduation-cap',
    GfShellDestination.messages => 'message-circle',
    GfShellDestination.notifications => 'bell',
  };

  String label(AppLocalizations l10n) => switch (this) {
    GfShellDestination.home => l10n.navHome,
    GfShellDestination.campus => l10n.navCampus,
    GfShellDestination.messages => l10n.navMessages,
    GfShellDestination.notifications => l10n.notificationsTitle,
  };

  String compactLabel(AppLocalizations l10n) => switch (this) {
    GfShellDestination.home => l10n.navHomeCompact,
    GfShellDestination.campus => l10n.navCampus,
    GfShellDestination.messages => l10n.navMessagesCompact,
    GfShellDestination.notifications => l10n.navNotificationsCompact,
  };
}

/// Connects persistent shell destinations with their page-owned scroll views.
///
/// Pages keep ownership of their [GfScrollToTopController]. The shell only
/// requests a user-initiated return to top when the active destination is
/// tapped again.
class GfTabScrollRegistry {
  final Map<GfShellDestination, GfScrollToTopController> _controllers =
      <GfShellDestination, GfScrollToTopController>{};

  void register(
    GfShellDestination destination,
    GfScrollToTopController controller,
  ) {
    _controllers[destination] = controller;
  }

  void unregister(
    GfShellDestination destination,
    GfScrollToTopController controller,
  ) {
    if (identical(_controllers[destination], controller)) {
      _controllers.remove(destination);
    }
  }

  Future<void> scrollToTop(GfShellDestination destination) async {
    await _controllers[destination]?.scrollToTop();
  }
}

final tabScrollRegistryProvider = Provider<GfTabScrollRegistry>(
  (Ref ref) => GfTabScrollRegistry(),
);
