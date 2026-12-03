import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';

import 'inline_video_player_card.dart';
import 'video_source.dart';

/// Rich-text embed card for a video uploaded straight into Canvas
/// (`media_attachments_iframe/<fileId>`).
///
/// Does not make any network requests when rendered; tapping plays it inline.
class CanvasMediaVideoCard extends StatelessWidget {
  const CanvasMediaVideoCard({super.key, required this.fileId});

  final int fileId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    return InlineVideoPlayerCard(
      source: CanvasMediaSource(fileId),
      title: l10n.canvasVideo,
      thumbnail: ColoredBox(color: colorScheme.primaryContainer),
    );
  }
}
