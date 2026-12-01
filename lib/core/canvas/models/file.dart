import 'json_helpers.dart';

class CanvasFolder {
  const CanvasFolder({
    required this.id,
    required this.name,
    this.fullName,
    this.parentFolderId,
    this.filesCount = 0,
    this.foldersCount = 0,
    this.forSubmissions = false,
    this.lockedForUser = false,
  });

  final int id;
  final String name;
  final String? fullName;
  final int? parentFolderId;
  final int filesCount;
  final int foldersCount;
  final bool forSubmissions;
  final bool lockedForUser;

  factory CanvasFolder.fromJson(Map<String, Object?> json) {
    return CanvasFolder(
      id: (json['id'] as num).toInt(),
      name: (json['name'] as String?) ?? '',
      fullName: json['full_name'] as String?,
      parentFolderId: parseInt(json['parent_folder_id']),
      filesCount: parseInt(json['files_count']) ?? 0,
      foldersCount: parseInt(json['folders_count']) ?? 0,
      forSubmissions: (json['for_submissions'] as bool?) ?? false,
      lockedForUser: (json['locked_for_user'] as bool?) ?? false,
    );
  }
}

class CanvasFile {
  const CanvasFile({
    required this.id,
    required this.displayName,
    this.folderId,
    this.filename,
    this.contentType,
    this.size = 0,
    this.url,
    this.updatedAt,
    this.lockedForUser = false,
  });

  final int id;
  final String displayName;
  final int? folderId;
  final String? filename;
  final String? contentType;
  final int size;
  final Uri? url;
  final DateTime? updatedAt;
  final bool lockedForUser;

  factory CanvasFile.fromJson(Map<String, Object?> json) {
    final displayName = (json['display_name'] as String?) ??
        (json['filename'] as String?) ??
        'file';
    return CanvasFile(
      id: (json['id'] as num).toInt(),
      displayName: displayName,
      folderId: parseInt(json['folder_id']),
      filename: json['filename'] as String?,
      contentType: json['content-type'] as String? ??
          json['content_type'] as String?,
      size: parseInt(json['size']) ?? 0,
      url: parseUri(json['url']),
      updatedAt: parseDate(json['updated_at']),
      lockedForUser: (json['locked_for_user'] as bool?) ?? false,
    );
  }
}
