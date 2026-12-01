import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import '../common/error_mapping.dart';
import '../common/errors.dart';

class UploadSource {
  const UploadSource({
    required this.fileName,
    required this.length,
    required this.contentType,
    required this.open,
  });

  final String fileName;
  final int length;
  final String contentType;
  final Stream<List<int>> Function() open;
}

/// Implements Canvas's 3-step file upload protocol.
class CanvasFileUploader {
  CanvasFileUploader({required this.authed, required this.bare});

  final Dio authed;
  final Dio bare;

  Future<int> upload(
    String initPath,
    UploadSource src, {
    Map<String, Object?> extra = const {},
  }) async {
    try {
      final initResp = await authed.post<Object?>(
        initPath,
        data: {
          'name': src.fileName,
          'size': src.length,
          'content_type': src.contentType,
          ...extra,
        },
      );
      final initJson = _asMap(initResp.data);
      final uploadUrl = initJson['upload_url'] as String?;
      final rawParams = initJson['upload_params'];
      if (uploadUrl == null || uploadUrl.isEmpty || rawParams is! Map) {
        throw const ServiceFailureException('Malformed upload init response');
      }

      final formData = FormData();
      for (final entry in rawParams.entries) {
        formData.fields.add(MapEntry('${entry.key}', '${entry.value ?? ''}'));
      }
      formData.files.add(
        MapEntry(
          'file',
          MultipartFile.fromStream(
            src.open,
            src.length,
            filename: src.fileName,
            contentType: DioMediaType.parse(src.contentType),
          ),
        ),
      );

      final uploadResp = await bare.post<Object?>(
        uploadUrl,
        data: formData,
        options: Options(
          followRedirects: false,
          validateStatus: (s) => s != null && s < 400,
        ),
      );

      final status = uploadResp.statusCode ?? 0;
      if (status >= 300 && status < 400) {
        final location = uploadResp.headers.value(HttpHeaders.locationHeader);
        if (location == null || location.isEmpty) {
          throw const ServiceFailureException(
            'Missing Location header after Canvas file upload',
          );
        }
        final resolved = Uri.parse(uploadUrl).resolve(location).toString();
        final confirmResp = await authed.get<Object?>(resolved);
        return _extractFileId(confirmResp.data);
      }

      return _extractFileId(uploadResp.data);
    } on CoreException {
      rethrow;
    } catch (e) {
      throw unwrapCoreException(e);
    }
  }

  int _extractFileId(Object? data) {
    final map = _asMap(data);
    final id = map['id'];
    if (id is num) return id.toInt();
    throw const ServiceFailureException('Missing uploaded file id');
  }

  Map<String, Object?> _asMap(Object? data) {
    final decoded = data is String ? jsonDecode(data) : data;
    if (decoded is Map<String, Object?>) return decoded;
    if (decoded is Map) return decoded.cast<String, Object?>();
    throw const ServiceFailureException('Expected JSON object from Canvas upload');
  }
}
