import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

/// Keep the top edge fixed while a banner or list of pins opens.
/// A zero-duration AnimatedSize can request layout during its own layout.
Widget feedDisclosure(BuildContext context, {required Widget child}) {
  if (GfMotion.reducedOf(context)) return child;
  return AnimatedSize(
    duration: GfMotion.layout,
    curve: GfMotion.layoutCurve,
    alignment: Alignment.topCenter,
    child: child,
  );
}
