import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';
import '../../theme/glass_preferences_provider.dart';

/// Appearance settings panel for Liquid Glass clarity (`clear` / `balanced` /
/// `frosted` / `off`), live miniature preview, optical hardware tier & system
/// override telemetry, and foldable side-rail ergonomics (`auto` / `trailing`
/// / `leading`).
class GlassAppearanceSection extends ConsumerWidget {
  const GlassAppearanceSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography typography = GfTheme.typographyOf(context);
    final GfGlassClarity selectedClarity = ref.watch(glassClarityProvider);
    final GfVerticalBarEdge? railOverride = ref.watch(railEdgeOverrideProvider);
    final GfOpticalEnvironment opticalEnv = ref.watch(
      opticalEnvironmentProvider,
    );
    final GfNativeWindowSnapshot? nativeWindow = ref.watch(
      nativeWindowSnapshotProvider,
    );

    final FoldableLayoutMetrics resolved = FoldableLayoutMetrics.fromContext(
      context,
      nativeWindow: nativeWindow,
      opticalEnvironment: opticalEnv,
      userRailEdgeOverride: railOverride,
      userClarity: selectedClarity,
    );

    final bool highContrast = MediaQuery.highContrastOf(context);
    final bool accessibleNav = MediaQuery.accessibleNavigationOf(context);
    final List<String> overrideReasons = <String>[
      if (opticalEnv.reduceTransparency)
        l10n.settingsGlassOverrideTransparency,
      if (opticalEnv.increaseContrast || highContrast)
        l10n.settingsGlassOverrideHighContrast,
      if (opticalEnv.lowPowerMode) l10n.settingsGlassOverrideLowPower,
      if (opticalEnv.thermalState != GfThermalState.nominal)
        l10n.settingsGlassOverrideThermal,
      if (accessibleNav) l10n.settingsGlassOverrideAssistive,
    ];

    final String tierLabel = switch (resolved.opticalTier) {
      GfOpticalTier.tierA => l10n.settingsGlassTierADesc,
      GfOpticalTier.tierB => l10n.settingsGlassTierBDesc,
      GfOpticalTier.tierC => l10n.settingsGlassTierCDesc,
    };

    final String clarityDescription = switch (selectedClarity) {
      GfGlassClarity.clear => l10n.settingsGlassClarityClearDesc,
      GfGlassClarity.balanced => l10n.settingsGlassClarityBalancedDesc,
      GfGlassClarity.frosted => l10n.settingsGlassClarityFrostedDesc,
      GfGlassClarity.off => l10n.settingsGlassClarityOffDesc,
    };

    final String railSelection = switch (railOverride) {
      null => 'auto',
      GfVerticalBarEdge.trailing => 'trailing',
      GfVerticalBarEdge.leading => 'leading',
    };

    return GfListSection(
      key: const ValueKey('settings-glass-section'),
      header: l10n.settingsLiquidGlassLayoutTitle,
      margin: EdgeInsets.zero,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.all(GfSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _LiquidGlassPreviewStage(
                clarity: resolved.clarity,
                tier: resolved.opticalTier,
                reduceTransparency:
                    opticalEnv.reduceTransparency ||
                    opticalEnv.increaseContrast ||
                    highContrast,
                usesFluidMotion: resolved.usesFluidMotion,
                railEdge: resolved.railEdge,
                badgeLabel: l10n.settingsGlassPreviewBadge,
              ),
              const SizedBox(height: GfSpace.md),
              GfText(
                l10n.settingsGlassClarityTitle,
                style: typography.subhead.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: GfSpace.sm),
              GfGlassSegmentedControl<GfGlassClarity>(
                key: const ValueKey('settings-glass-clarity'),
                segments: <GfGlassSegment<GfGlassClarity>>[
                  GfGlassSegment<GfGlassClarity>(
                    value: GfGlassClarity.clear,
                    label: l10n.settingsGlassClarityClear,
                  ),
                  GfGlassSegment<GfGlassClarity>(
                    value: GfGlassClarity.balanced,
                    label: l10n.settingsGlassClarityBalanced,
                  ),
                  GfGlassSegment<GfGlassClarity>(
                    value: GfGlassClarity.frosted,
                    label: l10n.settingsGlassClarityFrosted,
                  ),
                  GfGlassSegment<GfGlassClarity>(
                    value: GfGlassClarity.off,
                    label: l10n.settingsGlassClarityOff,
                  ),
                ],
                selected: selectedClarity,
                onSelected: (GfGlassClarity value) =>
                    ref.read(glassClarityProvider.notifier).setClarity(value),
              ),
              const SizedBox(height: GfSpace.xs),
              GfText(
                clarityDescription,
                style: typography.caption.copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: GfSpace.md),
              _OpticalTierBanner(
                key: const ValueKey('settings-glass-tier-banner'),
                tierText: l10n.settingsGlassTierLabel(tierLabel),
                tier: resolved.opticalTier,
                overrideNotice: overrideReasons.isEmpty
                    ? null
                    : l10n.settingsGlassSystemOverrideNotice(
                        overrideReasons.join(' · '),
                      ),
              ),
              const SizedBox(height: GfSpace.lg),
              GfDivider(color: colors.separator),
              const SizedBox(height: GfSpace.md),
              GfText(
                l10n.settingsRailEdgeTitle,
                style: typography.subhead.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: GfSpace.sm),
              GfGlassSegmentedControl<String>(
                key: const ValueKey('settings-rail-edge'),
                segments: <GfGlassSegment<String>>[
                  GfGlassSegment<String>(
                    value: 'auto',
                    label: l10n.settingsRailEdgeAuto,
                  ),
                  GfGlassSegment<String>(
                    value: 'trailing',
                    label: l10n.settingsRailEdgeTrailing,
                  ),
                  GfGlassSegment<String>(
                    value: 'leading',
                    label: l10n.settingsRailEdgeLeading,
                  ),
                ],
                selected: railSelection,
                onSelected: (String value) {
                  final GfVerticalBarEdge? next = switch (value) {
                    'trailing' => GfVerticalBarEdge.trailing,
                    'leading' => GfVerticalBarEdge.leading,
                    _ => null,
                  };
                  ref.read(railEdgeOverrideProvider.notifier).setEdge(next);
                },
              ),
              const SizedBox(height: GfSpace.xs),
              GfText(
                l10n.settingsRailEdgeDesc,
                style: typography.caption.copyWith(color: colors.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OpticalTierBanner extends StatelessWidget {
  const _OpticalTierBanner({
    super.key,
    required this.tierText,
    required this.tier,
    this.overrideNotice,
  });

  final String tierText;
  final GfOpticalTier tier;
  final String? overrideNotice;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography typography = GfTheme.typographyOf(context);
    final bool hasOverride = overrideNotice != null;
    final Color bg = hasOverride
        ? colors.warning.withValues(alpha: colors.isDark ? 0.16 : 0.12)
        : colors.surfaceTonal;
    final Color accent = hasOverride
        ? colors.toneOnSoft(GfTone.warning)
        : colors.primary;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(GfRadius.md),
        border: Border.all(
          color: (hasOverride ? colors.warning : colors.separator).withValues(
            alpha: hasOverride ? 0.35 : 0.7,
          ),
          width: gfPhysicalHairline(context),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: GfSpace.md,
          vertical: GfSpace.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                GfSymbol(
                  hasOverride ? 'circle-alert' : 'sparkles',
                  size: 16,
                  color: accent,
                ),
                const SizedBox(width: GfSpace.xs),
                Expanded(
                  child: GfText(
                    tierText,
                    style: typography.caption.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (overrideNotice != null) ...<Widget>[
              const SizedBox(height: 6),
              GfText(
                overrideNotice!,
                key: const ValueKey('settings-glass-system-override'),
                style: typography.caption.copyWith(color: colors.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Interactive miniature preview card rendering live [GfGlassSurface] controls
/// over campus-inspired background stripes and showing the active Duo rail side.
class _LiquidGlassPreviewStage extends StatelessWidget {
  const _LiquidGlassPreviewStage({
    required this.clarity,
    required this.tier,
    required this.reduceTransparency,
    required this.usesFluidMotion,
    required this.railEdge,
    required this.badgeLabel,
  });

  final GfGlassClarity clarity;
  final GfOpticalTier tier;
  final bool reduceTransparency;
  final bool usesFluidMotion;
  final GfVerticalBarEdge railEdge;
  final String badgeLabel;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography typography = GfTheme.typographyOf(context);
    final bool railLeft = railEdge == GfVerticalBarEdge.leading;
    final Duration railDuration = usesFluidMotion
        ? const Duration(milliseconds: 240)
        : Duration.zero;

    return ExcludeSemantics(
      child: ClipRRect(
        key: const ValueKey('settings-glass-preview'),
        borderRadius: BorderRadius.circular(GfRadius.lg),
        child: SizedBox(
          height: 156,
          child: GfGlassGroup(
            isolated: true,
            clarity: clarity,
            tier: tier,
            reduceTransparency: reduceTransparency,
            usesFluidMotion: usesFluidMotion,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: colors.isDark
                          ? <Color>[
                              const Color(0xFF0A0D16),
                              colors.primary.withValues(alpha: 0.28),
                              const Color(0xFF070707),
                            ]
                          : <Color>[
                              colors.canvas,
                              colors.primary.withValues(alpha: 0.14),
                              colors.info.withValues(alpha: 0.16),
                            ],
                    ),
                  ),
                ),
                Positioned(
                  left: -18,
                  top: -16,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.primary.withValues(
                        alpha: colors.isDark ? 0.34 : 0.26,
                      ),
                    ),
                    child: const SizedBox.square(dimension: 96),
                  ),
                ),
                Positioned(
                  right: 24,
                  bottom: -20,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.accent.withValues(
                        alpha: colors.isDark ? 0.32 : 0.24,
                      ),
                    ),
                    child: const SizedBox.square(dimension: 108),
                  ),
                ),
                // Opaque mock content rows scrolling behind floating chrome.
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    railLeft ? 58 : 16,
                    16,
                    railLeft ? 16 : 58,
                    16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _PreviewContentCard(colors: colors, widthFactor: 0.72),
                      const SizedBox(height: 8),
                      _PreviewContentCard(colors: colors, widthFactor: 0.56),
                    ],
                  ),
                ),
                // Top-left live preview badge pill.
                Positioned(
                  top: 10,
                  left: railLeft ? 58 : 12,
                  child: GfGlassSurface.regular(
                    shape: GfGlassShape.capsule,
                    clarity: clarity,
                    tier: tier,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    child: GfText(
                      badgeLabel,
                      style: typography.caption.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ),
                // Bottom floating glass capsule + tinted CTA orb.
                Positioned(
                  left: railLeft ? 58 : 16,
                  right: railLeft ? 16 : 58,
                  bottom: 12,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      GfGlassSurface.regular(
                        shape: GfGlassShape.capsule,
                        clarity: clarity,
                        tier: tier,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            GfSymbol('house', size: 16, color: colors.primary),
                            const SizedBox(width: 14),
                            GfSymbol(
                              'bell',
                              size: 16,
                              color: colors.textSecondary,
                            ),
                            const SizedBox(width: 14),
                            GfSymbol(
                              'mail',
                              size: 16,
                              color: colors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      GfGlassSurface.tinted(
                        shape: GfGlassShape.circle,
                        size: 36,
                        clarity: clarity,
                        tier: tier,
                        child: Center(
                          child: GfSymbol(
                            'sparkles',
                            size: 16,
                            color: colors.primaryContent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Animated Duo vertical side thumb-rail preview indicator.
                AnimatedAlign(
                  key: const ValueKey('settings-glass-preview-rail'),
                  duration: railDuration,
                  curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                  alignment: railLeft
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: GfGlassSurface.regular(
                      shape: GfGlassShape.capsule,
                      clarity: clarity,
                      tier: tier,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          GfSymbol('house', size: 14, color: colors.primary),
                          const SizedBox(height: 10),
                          GfSymbol(
                            'bell',
                            size: 14,
                            color: colors.textSecondary,
                          ),
                          const SizedBox(height: 10),
                          GfSymbol(
                            'mail',
                            size: 14,
                            color: colors.textSecondary,
                          ),
                        ],
                      ),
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

class _PreviewContentCard extends StatelessWidget {
  const _PreviewContentCard({required this.colors, required this.widthFactor});

  final GfColors colors;
  final double widthFactor;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.base100,
        borderRadius: BorderRadius.circular(GfRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            FractionallySizedBox(
              widthFactor: widthFactor,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.textPrimary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(GfRadius.full),
                ),
                child: const SizedBox(height: 8),
              ),
            ),
            const SizedBox(height: 6),
            FractionallySizedBox(
              widthFactor: 0.9,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.textSecondary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(GfRadius.full),
                ),
                child: const SizedBox(height: 6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
