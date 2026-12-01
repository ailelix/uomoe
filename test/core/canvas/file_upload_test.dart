import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/canvas/file_upload.dart';

import '../../support/fake_http_adapter.dart';

void main() {
  late FakeHttpAdapter authedAdapter;
  late FakeHttpAdapter bareAdapter;
  late CanvasFileUploader uploader;

  setUp(() {
    authedAdapter = FakeHttpAdapter();
    bareAdapter = FakeHttpAdapter();
    final authed = Dio(
      BaseOptions(
        baseUrl: 'https://canvas.manchester.ac.uk/api/v1/',
        headers: {'Authorization': 'Bearer tok'},
      ),
    )..httpClientAdapter = authedAdapter;
    final bare = Dio()..httpClientAdapter = bareAdapter;
    uploader = CanvasFileUploader(authed: authed, bare: bare);
  });

  UploadSource sampleSource() {
    final bytes = utf8.encode('hello world');
    return UploadSource(
      fileName: 'notes.txt',
      length: bytes.length,
      contentType: 'text/plain',
      open: () => Stream.value(bytes),
    );
  }

  test('3-step upload with 301 redirect sends no Authorization on step 2 and params before file', () async {
    authedAdapter.enqueue(
      const FakeResponse(
        200,
        body:
            '{"upload_url":"https://s3.example/upload","upload_params":{"key":"abc","acl":"private"}}',
      ),
    );
    bareAdapter.enqueue(
      const FakeResponse(
        301,
        headers: {
          'location': ['https://canvas.manchester.ac.uk/api/v1/files/777'],
        },
      ),
    );
    authedAdapter.enqueue(const FakeResponse(200, body: '{"id":777}'));

    final fileId = await uploader.upload(
      'courses/1/assignments/5/submissions/self/files',
      sampleSource(),
    );

    expect(fileId, 777);
    expect(bareAdapter.requests, hasLength(1));
    expect(bareAdapter.requests.single.headers.containsKey('Authorization'), isFalse);

    final bodyText = utf8.decode(bareAdapter.requestBodies.single, allowMalformed: true);
    final keyIdx = bodyText.indexOf('name="key"');
    final aclIdx = bodyText.indexOf('name="acl"');
    final fileIdx = bodyText.indexOf('name="file"');
    expect(keyIdx, greaterThan(-1));
    expect(aclIdx, greaterThan(keyIdx));
    expect(fileIdx, greaterThan(aclIdx));
  });

  test('returns id directly when step 2 responds 201 JSON', () async {
    authedAdapter.enqueue(
      const FakeResponse(
        200,
        body: '{"upload_url":"https://upload.example/u","upload_params":{}}',
      ),
    );
    bareAdapter.enqueue(const FakeResponse(201, body: '{"id":888}'));

    final fileId = await uploader.upload(
      'users/self/files',
      sampleSource(),
      extra: const {'parent_folder_path': 'conversation attachments'},
    );

    expect(fileId, 888);
    expect(authedAdapter.requests, hasLength(1));
  });
}
