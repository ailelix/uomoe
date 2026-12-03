import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/app/startup_redirect.dart';
import 'package:uomoe/core/uomoe_core.dart';

void main() {
  group('startupRedirect', () {
    test('redirects to disclaimer when never accepted', () {
      expect(
        startupRedirect(
          location: '/todo',
          acceptedDisclaimerVersion: null,
          onboardingCompleted: false,
          canvasState: SessionState.signedOut,
        ),
        '/onboarding/disclaimer',
      );
    });

    test('redirects to disclaimer when disclaimer version is bumped', () {
      expect(
        startupRedirect(
          location: '/todo',
          acceptedDisclaimerVersion: 0,
          onboardingCompleted: true,
          canvasState: SessionState.signedIn,
        ),
        '/onboarding/disclaimer',
      );
    });

    test('stays on disclaimer when disclaimer not yet accepted', () {
      expect(
        startupRedirect(
          location: '/onboarding/disclaimer',
          acceptedDisclaimerVersion: null,
          onboardingCompleted: false,
          canvasState: SessionState.signedOut,
        ),
        isNull,
      );
    });

    test('redirects to canvas login when disclaimer accepted but onboarding incomplete', () {
      expect(
        startupRedirect(
          location: '/todo',
          acceptedDisclaimerVersion: currentDisclaimerVersion,
          onboardingCompleted: false,
          canvasState: SessionState.signedOut,
        ),
        '/onboarding/canvas',
      );
    });

    test('redirects to canvas login when onboarding completed but signed out', () {
      expect(
        startupRedirect(
          location: '/settings',
          acceptedDisclaimerVersion: currentDisclaimerVersion,
          onboardingCompleted: true,
          canvasState: SessionState.signedOut,
        ),
        '/onboarding/canvas',
      );
    });

    test('stays on canvas login while signed out', () {
      expect(
        startupRedirect(
          location: '/onboarding/canvas',
          acceptedDisclaimerVersion: currentDisclaimerVersion,
          onboardingCompleted: true,
          canvasState: SessionState.signedOut,
        ),
        isNull,
      );
    });

    test('allows main routes when needsInteractiveLogin (uses banner, not onboarding)', () {
      expect(
        startupRedirect(
          location: '/todo',
          acceptedDisclaimerVersion: currentDisclaimerVersion,
          onboardingCompleted: true,
          canvasState: SessionState.needsInteractiveLogin,
        ),
        isNull,
      );
    });

    test('redirects away from onboarding routes once completed and signed in', () {
      expect(
        startupRedirect(
          location: '/onboarding/canvas',
          acceptedDisclaimerVersion: currentDisclaimerVersion,
          onboardingCompleted: true,
          canvasState: SessionState.signedIn,
        ),
        '/todo',
      );
      expect(
        startupRedirect(
          location: '/onboarding/disclaimer',
          acceptedDisclaimerVersion: currentDisclaimerVersion,
          onboardingCompleted: true,
          canvasState: SessionState.signedIn,
        ),
        '/todo',
      );
      expect(
        startupRedirect(
          location: '/onboarding/features',
          acceptedDisclaimerVersion: currentDisclaimerVersion,
          onboardingCompleted: true,
          canvasState: SessionState.signedIn,
        ),
        '/todo',
      );
    });

    test('allows normal app routes when completed and signed in', () {
      expect(
        startupRedirect(
          location: '/courses/42/modules',
          acceptedDisclaimerVersion: currentDisclaimerVersion,
          onboardingCompleted: true,
          canvasState: SessionState.signedIn,
        ),
        isNull,
      );
    });

    test('redirects root path to todo when completed and signed in', () {
      expect(
        startupRedirect(
          location: '/',
          acceptedDisclaimerVersion: currentDisclaimerVersion,
          onboardingCompleted: true,
          canvasState: SessionState.signedIn,
        ),
        '/todo',
      );
    });

    test('skips features page during onboarding when optional features are empty', () {
      expect(
        startupRedirect(
          location: '/onboarding/features',
          acceptedDisclaimerVersion: currentDisclaimerVersion,
          onboardingCompleted: false,
          canvasState: SessionState.signedIn,
          hasOptionalFeatures: false,
        ),
        '/onboarding/canvas',
      );
    });

    test('booking routes redirect to todo when booking is disabled', () {
      for (final location in [
        '/booking',
        '/booking/types/abc',
        '/booking/mine',
      ]) {
        expect(
          startupRedirect(
            location: location,
            acceptedDisclaimerVersion: currentDisclaimerVersion,
            onboardingCompleted: true,
            canvasState: SessionState.signedIn,
          ),
          '/todo',
        );
      }
    });

    test('booking routes allowed when enabled', () {
      expect(
        startupRedirect(
          location: '/booking/types/abc',
          acceptedDisclaimerVersion: currentDisclaimerVersion,
          onboardingCompleted: true,
          canvasState: SessionState.signedIn,
          bookingEnabled: true,
        ),
        isNull,
      );
    });

    test('routes to features page during onboarding when optional features exist', () {
      expect(
        startupRedirect(
          location: '/onboarding/canvas',
          acceptedDisclaimerVersion: currentDisclaimerVersion,
          onboardingCompleted: false,
          canvasState: SessionState.signedIn,
          hasOptionalFeatures: true,
        ),
        '/onboarding/features',
      );
      expect(
        startupRedirect(
          location: '/onboarding/features',
          acceptedDisclaimerVersion: currentDisclaimerVersion,
          onboardingCompleted: false,
          canvasState: SessionState.signedIn,
          hasOptionalFeatures: true,
        ),
        isNull,
      );
    });
  });
}
