import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';

import 'inline_video_player_card.dart';
import 'video_source.dart';

/// Fetches and caches [LectureVideoInfo] for a recording's [videoId].
final lectureVideoInfoProvider =
    FutureProvider.family<LectureVideoInfo, String>(
      (ref, videoId) => ref.watch(lectureVideoApiProvider).info(videoId),
    );

/// Rich-text embed card for a `video.manchester.ac.uk` lecture recording.
///
/// Plays inline in the host page after the first tap.
class LectureVideoCard extends ConsumerWidget {
  const LectureVideoCard({super.key, required this.videoId});

  final String videoId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();

    final api = ref.watch(lectureVideoApiProvider);
    final info = ref.watch(lectureVideoInfoProvider(videoId)).asData?.value;
    final title = (info?.title.isNotEmpty ?? false)
        ? info!.title
        : l10n.lectureRecording;
    final addedAt = info?.addedAt;
    final subtitle = addedAt == null
        ? l10n.lectureRecording
        : '${l10n.lectureRecording} · ${DateFormat.yMd(locale).format(addedAt)}';

    return InlineVideoPlayerCard(
      source: LectureSource(videoId),
      title: title,
      subtitle: subtitle,
      thumbnail: Image.network(
        api.thumbnailUrl(videoId).toString(),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) =>
            ColoredBox(color: colorScheme.primaryContainer),
      ),
    );
  }
}
