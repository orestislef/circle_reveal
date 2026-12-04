import 'dart:async';

import 'package:flutter/services.dart';

import 'reveal_style.dart';

/// Plays [haptic].
void playRevealHaptic(RevealHaptic haptic) {
  switch (haptic) {
    case RevealHaptic.none:
      break;
    case RevealHaptic.selection:
      unawaited(HapticFeedback.selectionClick());
    case RevealHaptic.light:
      unawaited(HapticFeedback.lightImpact());
    case RevealHaptic.medium:
      unawaited(HapticFeedback.mediumImpact());
    case RevealHaptic.heavy:
      unawaited(HapticFeedback.heavyImpact());
  }
}
