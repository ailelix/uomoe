import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Whether "share" for a local file means opening it with the system default
/// app (desktop) rather than showing the system share sheet (mobile).
bool shareOpensWithDefaultApp({TargetPlatform? platform, bool isWeb = kIsWeb}) {
  if (isWeb) return false;
  return switch (platform ?? defaultTargetPlatform) {
    TargetPlatform.linux ||
    TargetPlatform.macOS ||
    TargetPlatform.windows => true,
    TargetPlatform.android ||
    TargetPlatform.iOS ||
    TargetPlatform.fuchsia => false,
  };
}

/// Whether "show in folder" is offered: only desktop, since mobile app files
/// live in a private sandbox the system file manager can't browse.
bool canRevealInFileManager({TargetPlatform? platform, bool isWeb = kIsWeb}) =>
    shareOpensWithDefaultApp(platform: platform, isWeb: isWeb);

/// Formats [uri] as a GVariant string-array literal for `gdbus call`,
/// e.g. `['file:///a/b.pdf']`.
String gvariantStringArray(Uri uri) {
  final escaped = uri.toString().replaceAll(r'\', r'\\').replaceAll("'", r"\'");
  return "['$escaped']";
}

/// Opens the system file manager with [file] selected.
///
/// Linux uses the freedesktop `FileManager1.ShowItems` D-Bus call (supported
/// by Nautilus, Dolphin, Nemo, Thunar, ...) and falls back to opening the
/// containing folder. macOS uses `open -R`, Windows `explorer /select,`.
/// Returns `false` when nothing could be opened.
Future<bool> revealInFileManager(File file) async {
  try {
    if (Platform.isLinux) {
      final result = await Process.run('gdbus', [
        'call',
        '--session',
        '--dest',
        'org.freedesktop.FileManager1',
        '--object-path',
        '/org/freedesktop/FileManager1',
        '--method',
        'org.freedesktop.FileManager1.ShowItems',
        gvariantStringArray(Uri.file(file.path)),
        '',
      ]);
      if (result.exitCode == 0) return true;
      return await launchUrl(
        Uri.directory(file.parent.path),
        mode: LaunchMode.externalApplication,
      );
    }
    if (Platform.isMacOS) {
      final result = await Process.run('open', ['-R', file.path]);
      return result.exitCode == 0;
    }
    if (Platform.isWindows) {
      // explorer.exe returns 1 even on success, so only a crash counts.
      await Process.run('explorer.exe', ['/select,', file.path]);
      return true;
    }
  } catch (_) {
    return false;
  }
  return false;
}

/// Opens [file] with the system default app for its type.
///
/// On Linux this runs `xdg-open <path>` (detached) instead of launching a
/// `file://` URI: GIO resolves URIs by the `x-scheme-handler/file` default
/// first, so a user setting like `x-scheme-handler/file=thunar.desktop` would
/// open every file in the file manager. With a plain path, xdg-open picks the
/// app by MIME type. Falls back to `url_launcher` when xdg-open is missing.
Future<bool> openWithDefaultApp(File file) async {
  if (Platform.isLinux) {
    try {
      await Process.start('xdg-open', [
        file.path,
      ], mode: ProcessStartMode.detached);
      return true;
    } on ProcessException {
      // No xdg-utils: fall through to url_launcher.
    }
  }
  return launchUrl(Uri.file(file.path), mode: LaunchMode.externalApplication);
}

/// Builds a user-facing file name from [title], keeping the extension of
/// [storedPath] (e.g. `COMP22111 - 06-Oct.mp4` for `.../video.mp4`).
///
/// Characters that are invalid in file names on common platforms are replaced
/// with `_`. Falls back to the stored file's own name when [title] is blank.
String shareFileName(String title, String storedPath) {
  final storedName = storedPath.split(RegExp(r'[/\\]')).last;
  final dot = storedName.lastIndexOf('.');
  final ext = dot > 0 ? storedName.substring(dot) : '';
  final cleaned = title
      .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_')
      .trim();
  if (cleaned.isEmpty) return storedName;
  if (ext.isNotEmpty && cleaned.toLowerCase().endsWith(ext.toLowerCase())) {
    return cleaned;
  }
  return '$cleaned$ext';
}

/// Shares a downloaded [file]: opens it with the default app on desktop, or
/// shows the system share sheet on mobile, offering it as [fileName].
///
/// [context] anchors the share sheet on iPad. Returns `false` when the file
/// could not be opened or shared (a dismissed share sheet counts as success).
Future<bool> shareLocalFile(
  BuildContext context,
  File file, {
  required String fileName,
}) async {
  try {
    if (shareOpensWithDefaultApp()) return await openWithDefaultApp(file);
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        fileNameOverrides: [fileName],
        sharePositionOrigin: origin,
      ),
    );
    return result.status != ShareResultStatus.unavailable;
  } catch (_) {
    return false;
  }
}
