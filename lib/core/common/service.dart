/// University systems the core talks to on the student's behalf.
enum Service { canvas, resourceBooker }

/// Authentication state exposed per [Service].
enum SessionState { signedIn, needsInteractiveLogin, signedOut }

/// Outcome of an interactive login attempt.
enum LoginOutcome { success, cancelled }
