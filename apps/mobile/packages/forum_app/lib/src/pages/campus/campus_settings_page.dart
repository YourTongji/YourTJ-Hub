import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../current_user.dart';
import '../../navigation/reading_window.dart';
import '../../widgets/status_views.dart';
import 'campus_connection.dart';
import 'campus_helpers.dart';
import 'campus_private_surface.dart';
import 'campus_state.dart';

/// Connection management is isolated from the five school-content tabs.
class CampusSettingsPage extends StatelessWidget {
  const CampusSettingsPage({super.key});
  @override
  Widget build(BuildContext context) => ReadingPageWindow(
    maxContentWidth: 720,
    child: Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GfAppBar(
        style: GfAppBarStyle.floatingGlass,
        title: GfText(AppLocalizations.of(context).campusSettings),
      ),
      body: CampusPrivateSurface(
        builder: (_) => ProviderScope(
          overrides: [
            campusControllerProvider.overrideWith(
              (ref) => createCampusController(ref, initialTab: 'connection'),
            ),
          ],
          child: const _ConnectionSettings(),
        ),
      ),
    ),
  );
}

class _ConnectionSettings extends ConsumerWidget {
  const _ConnectionSettings();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final user = ref.watch(currentUserProvider);
    // extendBodyBehindAppBar already adds the bar to the body padding.
    final topInset = MediaQuery.paddingOf(context).top;
    if (user.isLoading) {
      return Padding(
        padding: EdgeInsets.only(top: topInset),
        child: const GfLoading(),
      );
    }
    if (user.valueOrNull == null) {
      return Padding(
        padding: EdgeInsets.only(top: topInset),
        child: GfEmpty(message: l.authLoginTitle),
      );
    }
    final state = ref.watch(campusControllerProvider);
    final window = FoldableLayoutMetrics.of(context);
    final native = window.nativeWindow;
    final fold = window.hingeRect;
    final padding = EdgeInsets.fromLTRB(20, topInset + 20, 20, 20);
    return LayoutBuilder(
      builder: (context, constraints) {
        // The navigator may start below a development notice. Measure the
        // start of the lower display from the bottom of this scroll view.
        final summaryHeight =
            fold != null &&
                window.hasHorizontalHinge &&
                native != null &&
                native.size == window.size &&
                native.divisionRects.contains(fold)
            ? constraints.maxHeight -
                  (window.size.height - fold.bottom) -
                  padding.top
            : 0.0;
        return ListView(
          padding: padding,
          children: [
            if (state.loading)
              const GfLoading()
            else if (state.status == null)
              GfErrorRetry(
                message: campusError(l, state.error),
                onRetry: () =>
                    ref.read(campusControllerProvider.notifier).refresh(),
              )
            else
              CampusConnection(minSummaryHeight: summaryHeight),
          ],
        );
      },
    );
  }
}
