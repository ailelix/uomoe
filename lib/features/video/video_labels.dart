import 'package:uomoe/app/l10n/app_localizations.dart';

import 'video_source.dart';

/// Localised kind label for [source], used as a fallback title or subtitle.
String videoKindLabel(AppLocalizations l10n, VideoSource? source) {
  return switch (source) {
    StudioSource() => l10n.studioVideo,
    CanvasMediaSource() => l10n.canvasVideo,
    LectureSource() || null => l10n.lectureRecording,
  };
}
