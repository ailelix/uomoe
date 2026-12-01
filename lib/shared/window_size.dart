/// Material 3 adaptive window size classes (spec §5.4).
enum WindowClass { compact, medium, expanded }

/// Maps a logical viewport width to its [WindowClass].
///
/// - `< 600` → [WindowClass.compact]
/// - `600..839` → [WindowClass.medium]
/// - `>= 840` → [WindowClass.expanded]
WindowClass windowClassFor(double width) {
  if (width < 600) return WindowClass.compact;
  if (width < 840) return WindowClass.medium;
  return WindowClass.expanded;
}
