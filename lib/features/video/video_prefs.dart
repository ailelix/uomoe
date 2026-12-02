import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/app/settings/settings_providers.dart';

/// Saved playback position and total duration for a lecture recording.
class SavedProgress {
  const SavedProgress({required this.position, required this.duration});

  final Duration position;
  final Duration duration;
}

/// SharedPreferences-backed playback preferences and per-video positions.
class VideoPrefs {
  VideoPrefs(this._prefs);

  static const _positionsKey = 'video.positions';
  static const _speedKey = 'video.speed';
  static const _captionsKey = 'video.captions';
  static const _volumeKey = 'video.volume';

  final SharedPreferences _prefs;

  /// Returns saved progress for [videoId], or `null` if absent or malformed.
  SavedProgress? progress(String videoId) {
    final map = _readPositionsMap();
    final entry = map[videoId];
    if (entry is! Map) return null;
    final pos = entry['pos'];
    final dur = entry['dur'];
    if (pos is! num || dur is! num) return null;
    return SavedProgress(
      position: Duration(seconds: pos.round()),
      duration: Duration(seconds: dur.round()),
    );
  }

  /// Saves [position] and [duration] (in whole seconds) for [videoId].
  Future<void> saveProgress(
    String videoId,
    Duration position,
    Duration duration,
  ) async {
    final map = _readPositionsMap();
    map[videoId] = <String, int>{
      'pos': position.inSeconds,
      'dur': duration.inSeconds,
    };
    await _prefs.setString(_positionsKey, jsonEncode(map));
  }

  /// Removes any saved progress for [videoId].
  Future<void> clearProgress(String videoId) async {
    final map = _readPositionsMap();
    if (!map.containsKey(videoId)) return;
    map.remove(videoId);
    await _prefs.setString(_positionsKey, jsonEncode(map));
  }

  double get speed => _prefs.getDouble(_speedKey) ?? 1.0;

  Future<void> setSpeed(double value) => _prefs.setDouble(_speedKey, value);

  bool get captions => _prefs.getBool(_captionsKey) ?? false;

  Future<void> setCaptions(bool value) => _prefs.setBool(_captionsKey, value);

  double get volume => (_prefs.getDouble(_volumeKey) ?? 1.0).clamp(0.0, 1.0);

  Future<void> setVolume(double value) =>
      _prefs.setDouble(_volumeKey, value.clamp(0.0, 1.0).toDouble());

  Map<String, Object?> _readPositionsMap() {
    final raw = _prefs.getString(_positionsKey);
    if (raw == null || raw.isEmpty) return <String, Object?>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map(
          (key, value) => MapEntry(key.toString(), value),
        );
      }
    } on FormatException {
      // Corrupt JSON falls back to empty positions rather than throwing.
    }
    return <String, Object?>{};
  }
}

/// Provides [VideoPrefs] backed by [sharedPreferencesProvider].
final videoPrefsProvider = Provider<VideoPrefs>(
  (ref) => VideoPrefs(ref.watch(sharedPreferencesProvider)),
);
