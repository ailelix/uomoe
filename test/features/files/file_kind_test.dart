import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/files/file_kind.dart';
import 'package:uomoe/features/files/files_helpers.dart';

void main() {
  group('fileKindOf — MIME detection', () {
    test('detects PDF MIME types (including parameters and case)', () {
      expect(fileKindOf('application/pdf', 'unknown.bin'), FileKind.pdf);
      expect(
        fileKindOf('Application/PDF; charset=utf-8', 'noext'),
        FileKind.pdf,
      );
      expect(fileKindOf('application/x-pdf', 'doc'), FileKind.pdf);
    });

    test('detects raster image MIME types', () {
      expect(fileKindOf('image/png', 'blob'), FileKind.image);
      expect(fileKindOf('image/jpeg', 'blob'), FileKind.image);
      expect(fileKindOf('image/gif', 'blob'), FileKind.image);
      expect(fileKindOf('image/webp', 'blob'), FileKind.image);
      expect(fileKindOf('image/bmp', 'blob'), FileKind.image);
    });

    test('maps SVG MIME type to other because Image.file cannot decode SVG', () {
      expect(fileKindOf('image/svg+xml', 'diagram.svg'), FileKind.other);
    });

    test('detects Office MIME types (Word, PowerPoint, Excel)', () {
      expect(
        fileKindOf('application/msword', 'notes.bin'),
        FileKind.office,
      );
      expect(
        fileKindOf(
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
          'notes',
        ),
        FileKind.office,
      );
      expect(
        fileKindOf('application/vnd.ms-powerpoint', 'slides'),
        FileKind.office,
      );
      expect(
        fileKindOf(
          'application/vnd.openxmlformats-officedocument.presentationml.presentation',
          'slides',
        ),
        FileKind.office,
      );
      expect(
        fileKindOf('application/vnd.ms-excel', 'sheet'),
        FileKind.office,
      );
      expect(
        fileKindOf(
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          'sheet',
        ),
        FileKind.office,
      );
    });

    test('prefers MIME type over conflicting extension', () {
      expect(fileKindOf('application/pdf', 'actually.png'), FileKind.pdf);
      expect(fileKindOf('image/png', 'actually.pdf'), FileKind.image);
    });
  });

  group('fileKindOf — extension fallback', () {
    test('falls back to office for application/octet-stream + .PPTX', () {
      expect(
        fileKindOf('application/octet-stream', 'Lecture 01.PPTX'),
        FileKind.office,
      );
    });

    test('detects all office extensions case-insensitively', () {
      for (final ext in ['ppt', 'pptx', 'doc', 'docx', 'xls', 'xlsx']) {
        expect(
          fileKindOf('application/octet-stream', 'file.$ext'),
          FileKind.office,
          reason: '.$ext',
        );
        expect(
          fileKindOf('', 'FILE.${ext.toUpperCase()}'),
          FileKind.office,
          reason: '.${ext.toUpperCase()}',
        );
      }
    });

    test('detects image extensions (.jpeg, .png, .jpg, .gif, .webp, .bmp)', () {
      expect(fileKindOf('', 'photo.jpeg'), FileKind.image);
      expect(fileKindOf('application/octet-stream', 'icon.png'), FileKind.image);
      expect(fileKindOf('', 'SCAN.JPG'), FileKind.image);
      expect(fileKindOf('', 'anim.gif'), FileKind.image);
      expect(fileKindOf('', 'hero.webp'), FileKind.image);
      expect(fileKindOf('', 'bitmap.bmp'), FileKind.image);
    });

    test('detects .pdf extension fallback', () {
      expect(
        fileKindOf('application/octet-stream', 'syllabus.PDF'),
        FileKind.pdf,
      );
    });

    test('returns other for unknown MIME and extension', () {
      expect(fileKindOf('application/zip', 'archive.zip'), FileKind.other);
      expect(fileKindOf('text/plain', 'readme.txt'), FileKind.other);
      expect(fileKindOf('application/octet-stream', 'README'), FileKind.other);
      expect(fileKindOf('', '.pdf'), FileKind.other);
      expect(fileKindOf('', 'trailing.'), FileKind.other);
      expect(fileKindOf('', ''), FileKind.other);
    });
  });

  group('formatFileSize', () {
    test('formats bytes, KB, MB, and GB', () {
      expect(formatFileSize(-5), '0 B');
      expect(formatFileSize(0), '0 B');
      expect(formatFileSize(512), '512 B');
      expect(formatFileSize(1023), '1023 B');
      expect(formatFileSize(1024), '1.0 KB');
      expect(formatFileSize(1536), '1.5 KB');
      expect(formatFileSize(1024 * 1024), '1.0 MB');
      expect(formatFileSize((2.5 * 1024 * 1024).round()), '2.5 MB');
      expect(formatFileSize(1024 * 1024 * 1024), '1.0 GB');
    });
  });

  group('buildFolderBreadcrumbs', () {
    const root = CanvasFolder(id: 1, name: 'course files');
    const week1 = CanvasFolder(
      id: 10,
      name: 'Week 1',
      parentFolderId: 1,
    );
    const slides = CanvasFolder(
      id: 20,
      name: 'Slides',
      parentFolderId: 10,
    );

    test('returns only root when currentFolderId is null or root', () {
      final crumbsNull = buildFolderBreadcrumbs(
        rootFolder: root,
        currentFolderId: null,
        knownFolders: const {},
        rootLabel: 'Files',
      );
      expect(crumbsNull, [
        const FolderBreadcrumb(folderId: 1, label: 'Files', isRoot: true),
      ]);

      final crumbsRoot = buildFolderBreadcrumbs(
        rootFolder: root,
        currentFolderId: 1,
        knownFolders: const {1: root},
        rootLabel: 'Files',
      );
      expect(crumbsRoot, [
        const FolderBreadcrumb(folderId: 1, label: 'Files', isRoot: true),
      ]);
    });

    test('builds root -> parent -> child chain from known folders', () {
      final crumbs = buildFolderBreadcrumbs(
        rootFolder: root,
        currentFolderId: 20,
        knownFolders: const {1: root, 10: week1, 20: slides},
        rootLabel: 'Files',
      );
      expect(crumbs, [
        const FolderBreadcrumb(folderId: 1, label: 'Files', isRoot: true),
        const FolderBreadcrumb(folderId: 10, label: 'Week 1'),
        const FolderBreadcrumb(folderId: 20, label: 'Slides'),
      ]);
    });

    test('handles unknown deep-linked folder gracefully', () {
      final crumbs = buildFolderBreadcrumbs(
        rootFolder: root,
        currentFolderId: 99,
        knownFolders: const {1: root},
        rootLabel: 'Files',
        unknownFolderLabel: (id) => 'Folder $id',
      );
      expect(crumbs, [
        const FolderBreadcrumb(folderId: 1, label: 'Files', isRoot: true),
        const FolderBreadcrumb(folderId: 99, label: 'Folder 99'),
      ]);
    });

    test('guards against cycles in parentFolderId', () {
      const a = CanvasFolder(id: 10, name: 'A', parentFolderId: 20);
      const b = CanvasFolder(id: 20, name: 'B', parentFolderId: 10);
      final crumbs = buildFolderBreadcrumbs(
        rootFolder: root,
        currentFolderId: 20,
        knownFolders: const {1: root, 10: a, 20: b},
        rootLabel: 'Files',
      );
      expect(crumbs.map((c) => c.folderId).toList(), [1, 10, 20]);
    });
  });

  group('sortDownloadsBySizeDesc & totalDownloadsSize', () {
    DownloadedFile makeDownload({
      required int id,
      required String name,
      required int size,
      required DateTime at,
    }) {
      return DownloadedFile(
        fileId: id,
        displayName: name,
        file: File('/tmp/$id/$name'),
        size: size,
        downloadedAt: at,
      );
    }

    test('sorts by size descending, then downloadedAt desc, then name asc', () {
      final t1 = DateTime.utc(2026, 12, 1, 10);
      final t2 = DateTime.utc(2026, 12, 1, 12);
      final items = [
        makeDownload(id: 1, name: 'small.pdf', size: 100, at: t2),
        makeDownload(id: 2, name: 'b.pdf', size: 500, at: t1),
        makeDownload(id: 3, name: 'a.pdf', size: 500, at: t1),
        makeDownload(id: 4, name: 'newer.pdf', size: 500, at: t2),
        makeDownload(id: 5, name: 'big.pdf', size: 2048, at: t1),
      ];

      final sorted = sortDownloadsBySizeDesc(items);
      expect(sorted.map((e) => e.fileId).toList(), [5, 4, 3, 2, 1]);
      expect(totalDownloadsSize(items), 3648);
    });

    test('totalDownloadsSize returns 0 for empty iterable', () {
      expect(totalDownloadsSize(const []), 0);
    });
  });

  group('mergeUniqueById & isFilesForbiddenError', () {
    test('mergeUniqueById keeps firstPage order and deduplicates extras', () {
      const f1 = CanvasFile(id: 1, displayName: 'Fresh 1');
      const f2 = CanvasFile(id: 2, displayName: 'Fresh 2');
      const f1Stale = CanvasFile(id: 1, displayName: 'Stale 1');
      const f3 = CanvasFile(id: 3, displayName: 'Extra 3');

      final merged = mergeUniqueById<CanvasFile>(
        const [f1, f2],
        const [f1Stale, f3],
        (f) => f.id,
      );

      expect(merged.map((f) => f.id).toList(), [1, 2, 3]);
      expect(merged.first.displayName, 'Fresh 1');
    });

    test('isFilesForbiddenError matches only ServerRejectedException(403)', () {
      expect(
        isFilesForbiddenError(const ServerRejectedException(403, 'forbidden')),
        isTrue,
      );
      expect(
        isFilesForbiddenError(const ServerRejectedException(404, 'not found')),
        isFalse,
      );
      expect(isFilesForbiddenError(const OfflineException()), isFalse);
      expect(isFilesForbiddenError(Exception('other')), isFalse);
    });
  });
}
