import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:video_player/video_player.dart';

import 'player_logic.dart';

/// Formats a playback duration as `mm:ss`, or `h:mm:ss` when >= 1 hour.
String formatVideoDuration(Duration duration) {
  final totalSeconds = duration.inSeconds.clamp(0, 359999);
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  if (hours > 0) return '$hours:$mm:$ss';
  return '$mm:$ss';
}

/// Overlay control bar for [VideoPlayerPage].
class PlayerControls extends StatefulWidget {
  const PlayerControls({
    super.key,
    required this.value,
    required this.visible,
    required this.showVolume,
    required this.volume,
    required this.speed,
    required this.captionsAvailable,
    required this.captionsEnabled,
    required this.isFullscreen,
    required this.onTogglePlay,
    required this.onSeekTo,
    required this.onSeekBy,
    required this.onVolumeChanged,
    required this.onToggleMute,
    required this.onSpeedChanged,
    required this.onToggleCaptions,
    required this.onToggleFullscreen,
    required this.onUserInteraction,
    required this.onRestoreFocus,
  });

  final VideoPlayerValue value;
  final bool visible;
  final bool showVolume;
  final double volume;
  final double speed;
  final bool captionsAvailable;
  final bool captionsEnabled;
  final bool isFullscreen;
  final VoidCallback onTogglePlay;
  final ValueChanged<Duration> onSeekTo;
  final ValueChanged<Duration> onSeekBy;
  final ValueChanged<double> onVolumeChanged;
  final VoidCallback onToggleMute;
  final ValueChanged<double> onSpeedChanged;
  final VoidCallback onToggleCaptions;
  final VoidCallback onToggleFullscreen;
  final VoidCallback onUserInteraction;
  final VoidCallback onRestoreFocus;

  @override
  State<PlayerControls> createState() => _PlayerControlsState();
}

class _PlayerControlsState extends State<PlayerControls> {
  // Widths inside the controls' 12 px side padding.

  /// Below this width the time label leaves the button row.
  static const double _compactWidth = 480;

  /// Below this width (inline cards on small phones) the ±10 s buttons go
  /// too; double-tapping either half of the video still seeks.
  static const double _narrowWidth = 320;

  double? _dragMs;

  double _bufferedEndMs(double maxMs) {
    var maxEnd = 0;
    for (final range in widget.value.buffered) {
      final end = range.end.inMilliseconds;
      if (end > maxEnd) maxEnd = end;
    }
    return maxEnd.toDouble().clamp(0.0, maxMs);
  }

  String _formatSpeed(double speed) {
    if (speed == speed.roundToDouble()) return '${speed.toInt()}x';
    return '${speed}x';
  }

  IconData _volumeIcon(double volume) {
    if (volume <= 0) return Icons.volume_off;
    if (volume < 0.5) return Icons.volume_down;
    return Icons.volume_up;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final duration = widget.value.duration;
    final maxMs = duration.inMilliseconds > 0
        ? duration.inMilliseconds.toDouble()
        : 1.0;
    final positionMs = widget.value.position.inMilliseconds.toDouble().clamp(
      0.0,
      maxMs,
    );
    final activeMs = (_dragMs ?? positionMs).clamp(0.0, maxMs);
    final activePosition = Duration(milliseconds: activeMs.round());
    final bufferedMs = _bufferedEndMs(maxMs);
    final timeLabel = Text(
      '${formatVideoDuration(activePosition)} / ${formatVideoDuration(duration)}',
      style: const TextStyle(color: Colors.white, fontSize: 13),
    );

    return IgnorePointer(
      ignoring: !widget.visible,
      child: AnimatedOpacity(
        opacity: widget.visible ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 180),
        child: ExcludeFocus(
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Color(0x99000000),
                  Color(0xCC000000),
                ],
              ),
            ),
            padding: const EdgeInsets.fromLTRB(12, 24, 12, 8),
            child: SafeArea(
              top: false,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // Phones in portrait cannot fit the time label in the
                  // button row; it moves above the seek bar so the row keeps
                  // the fullscreen button on screen.
                  final compact = constraints.maxWidth < _compactWidth;
                  final narrow = constraints.maxWidth < _narrowWidth;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (compact)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: timeLabel,
                          ),
                        ),
                      if (_dragMs != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xCC000000),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            formatVideoDuration(activePosition),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 6,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 12,
                          ),
                          activeTrackColor: Colors.white,
                          secondaryActiveTrackColor: Colors.white54,
                          inactiveTrackColor: Colors.white24,
                          thumbColor: Colors.white,
                        ),
                        child: Slider(
                          value: activeMs,
                          max: maxMs,
                          secondaryTrackValue: bufferedMs,
                          onChangeStart: (v) {
                            widget.onUserInteraction();
                            setState(() => _dragMs = v);
                          },
                          onChanged: (v) {
                            widget.onUserInteraction();
                            setState(() => _dragMs = v);
                          },
                          onChangeEnd: (v) {
                            widget.onUserInteraction();
                            setState(() => _dragMs = null);
                            widget.onSeekTo(Duration(milliseconds: v.round()));
                          },
                        ),
                      ),
                      Row(
                        children: [
                          if (!narrow)
                            IconButton(
                              color: Colors.white,
                              icon: const Icon(Icons.replay_10),
                              onPressed: () {
                                widget.onUserInteraction();
                                widget.onSeekBy(-buttonSeekStep);
                              },
                            ),
                          IconButton(
                            color: Colors.white,
                            icon: Icon(
                              widget.value.isPlaying
                                  ? Icons.pause
                                  : Icons.play_arrow,
                            ),
                            onPressed: () {
                              widget.onUserInteraction();
                              widget.onTogglePlay();
                            },
                          ),
                          if (!narrow)
                            IconButton(
                              color: Colors.white,
                              icon: const Icon(Icons.forward_10),
                              onPressed: () {
                                widget.onUserInteraction();
                                widget.onSeekBy(buttonSeekStep);
                              },
                            ),
                          if (!compact) ...[
                            const SizedBox(width: 8),
                            timeLabel,
                          ],
                          const Spacer(),
                          if (widget.showVolume) ...[
                            IconButton(
                              color: Colors.white,
                              icon: Icon(_volumeIcon(widget.volume)),
                              onPressed: () {
                                widget.onUserInteraction();
                                widget.onToggleMute();
                              },
                            ),
                            SizedBox(
                              width: 92,
                              child: SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  trackHeight: 2,
                                  thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 5,
                                  ),
                                  overlayShape: const RoundSliderOverlayShape(
                                    overlayRadius: 10,
                                  ),
                                  activeTrackColor: Colors.white,
                                  inactiveTrackColor: Colors.white24,
                                  thumbColor: Colors.white,
                                ),
                                child: Slider(
                                  value: widget.volume.clamp(0.0, 1.0),
                                  onChanged: (v) {
                                    widget.onUserInteraction();
                                    widget.onVolumeChanged(v);
                                  },
                                ),
                              ),
                            ),
                          ],
                          PopupMenuButton<double>(
                            tooltip: l10n.videoSpeed,
                            initialValue: widget.speed,
                            onOpened: widget.onUserInteraction,
                            onCanceled: () {
                              widget.onUserInteraction();
                              widget.onRestoreFocus();
                            },
                            onSelected: (value) {
                              widget.onUserInteraction();
                              widget.onSpeedChanged(value);
                              widget.onRestoreFocus();
                            },
                            itemBuilder: (context) => [
                              for (final step in speedSteps)
                                PopupMenuItem<double>(
                                  value: step,
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 24,
                                        child: step == widget.speed
                                            ? const Icon(Icons.check, size: 18)
                                            : null,
                                      ),
                                      Text(_formatSpeed(step)),
                                    ],
                                  ),
                                ),
                            ],
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              child: Text(
                                _formatSpeed(widget.speed),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                          if (widget.captionsAvailable)
                            IconButton(
                              tooltip: l10n.videoCaptions,
                              color: widget.captionsEnabled
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.white70,
                              icon: Icon(
                                widget.captionsEnabled
                                    ? Icons.closed_caption
                                    : Icons.closed_caption_off,
                              ),
                              onPressed: () {
                                widget.onUserInteraction();
                                widget.onToggleCaptions();
                              },
                            ),
                          IconButton(
                            tooltip: widget.isFullscreen
                                ? l10n.videoExitFullscreen
                                : l10n.videoFullscreen,
                            color: Colors.white,
                            icon: Icon(
                              widget.isFullscreen
                                  ? Icons.fullscreen_exit
                                  : Icons.fullscreen,
                            ),
                            onPressed: () {
                              widget.onUserInteraction();
                              widget.onToggleFullscreen();
                            },
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
