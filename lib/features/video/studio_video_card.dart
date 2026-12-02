import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';

import 'inline_video_player_card.dart';
import 'video_source.dart';

/// Rich-text embed card for a Canvas Studio video.
///
/// Does not make any network requests when rendered; tapping plays it inline.
class StudioVideoCard extends StatelessWidget {
  const StudioVideoCard({
    super.key,
    required this.courseId,
    required this.mediaId,
    this.startAt = Duration.zero,
  });

  final int courseId;
  final String mediaId;
  final Duration startAt;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    return InlineVideoPlayerCard(
      source: StudioSource(
        courseId: courseId,
        mediaId: mediaId,
        startAt: startAt,
      ),
      title: l10n.studioVideo,
      thumbnail: ColoredBox(color: colorScheme.primaryContainer),
    );
  }
}
