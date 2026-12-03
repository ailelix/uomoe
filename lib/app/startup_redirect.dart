import 'package:uomoe/core/uomoe_core.dart';

/// Current version of the disclaimer text. Incrementing this forces users to
/// review and accept the updated disclaimer before continuing.
const int currentDisclaimerVersion = 1;

/// Pure startup and onboarding redirect rules (spec §6.1).
///
/// Returns the target route path when a redirect is required, or `null` when
/// [location] may be displayed as-is.
///
/// `/onboarding/*` locations are only allowed while onboarding is required.
String? startupRedirect({
  required String location,
  required int? acceptedDisclaimerVersion,
  required bool onboardingCompleted,
  required SessionState canvasState,
  bool hasOptionalFeatures = false,
  bool bookingEnabled = false,
}) {
  if (acceptedDisclaimerVersion != currentDisclaimerVersion) {
    return location == '/onboarding/disclaimer'
        ? null
        : '/onboarding/disclaimer';
  }

  if (!onboardingCompleted) {
    if (canvasState == SessionState.signedOut) {
      return location == '/onboarding/canvas' ? null : '/onboarding/canvas';
    }
    if (hasOptionalFeatures) {
      return location == '/onboarding/features' ? null : '/onboarding/features';
    }
    if (location == '/onboarding/canvas') {
      return null;
    }
    return '/onboarding/canvas';
  }

  if (canvasState == SessionState.signedOut) {
    return location == '/onboarding/canvas' ? null : '/onboarding/canvas';
  }

  if (location == '/' || location.startsWith('/onboarding')) {
    return '/todo';
  }

  if ((location == '/booking' || location.startsWith('/booking/')) &&
      !bookingEnabled) {
    return '/todo';
  }

  return null;
}
