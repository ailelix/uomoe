/// Coarse preview category for a Canvas file (spec §6.7).
enum FileKind { pdf, image, office, other }

const Set<String> _pdfMimeTypes = {
  'application/pdf',
  'application/x-pdf',
};

const Set<String> _officeMimeTypes = {
  // Word
  'application/msword',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'application/vnd.ms-word.document.macroenabled.12',
  // PowerPoint
  'application/vnd.ms-powerpoint',
  'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  'application/vnd.ms-powerpoint.presentation.macroenabled.12',
  'application/vnd.openxmlformats-officedocument.presentationml.slideshow',
  // Excel
  'application/vnd.ms-excel',
  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'application/vnd.ms-excel.sheet.macroenabled.12',
};

const Set<String> _imageExtensions = {
  'png',
  'jpg',
  'jpeg',
  'gif',
  'webp',
  'bmp',
  'wbmp',
};

const Set<String> _officeExtensions = {
  'ppt',
  'pptx',
  'doc',
  'docx',
  'xls',
  'xlsx',
};

/// Classifies a file by MIME [contentType] first, falling back to the
/// case-insensitive extension of [fileName] when the MIME type is missing or
/// generic (e.g. `application/octet-stream`).
///
/// Vector `image/svg+xml` / `.svg` files map to [FileKind.other] because
/// Flutter's `Image.file` only decodes raster image formats.
FileKind fileKindOf(String contentType, String fileName) {
  final mime = _normalizeMime(contentType);
  if (mime.isNotEmpty) {
    if (_pdfMimeTypes.contains(mime)) {
      return FileKind.pdf;
    }
    if (mime.startsWith('image/')) {
      if (mime == 'image/svg+xml') {
        return FileKind.other;
      }
      return FileKind.image;
    }
    if (_officeMimeTypes.contains(mime)) {
      return FileKind.office;
    }
  }

  final ext = _extractExtension(fileName);
  if (ext == null) return FileKind.other;
  if (ext == 'pdf') return FileKind.pdf;
  if (_imageExtensions.contains(ext)) return FileKind.image;
  if (_officeExtensions.contains(ext)) return FileKind.office;
  return FileKind.other;
}

String _normalizeMime(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  final semicolon = trimmed.indexOf(';');
  final essence = semicolon == -1 ? trimmed : trimmed.substring(0, semicolon);
  return essence.trim().toLowerCase();
}

String? _extractExtension(String fileName) {
  final trimmed = fileName.trim();
  if (trimmed.isEmpty) return null;
  final lastSlash = trimmed.lastIndexOf(RegExp(r'[/\\]'));
  final baseName = lastSlash == -1 ? trimmed : trimmed.substring(lastSlash + 1);
  final dot = baseName.lastIndexOf('.');
  if (dot <= 0 || dot == baseName.length - 1) return null;
  return baseName.substring(dot + 1).toLowerCase();
}
