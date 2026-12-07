import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/auth/resource_booker/rb_config.dart';
import 'package:uomoe/core/resource_booker/rb_http.dart';
import 'package:uomoe/core/uomoe_core.dart';

import '../../support/fake_http_adapter.dart';

void main() {
  late FakeHttpAdapter adapter;
  late RbClient client;

  setUp(() {
    adapter = FakeHttpAdapter();
    final http = RbHttp(
      dio: Dio()..httpClientAdapter = adapter,
      config: () async => RbConfig(
        apiBase: Uri.parse('https://api.example/api/'),
        clientId: 'c',
        authorizeUrl: Uri.parse('https://auth.example/issue/oauth'),
        redirectUrl: Uri.parse(rbSiteOrigin),
      ),
    );
    client = RbClient(http);
  });

  Map<String, Object?> bodyAt(int index) =>
      jsonDecode(utf8.decode(adapter.requestBodies[index]))
          as Map<String, Object?>;

  test('resourceDetail reads capacity from properties', () async {
    adapter.enqueue(
      FakeResponse(
        200,
        body: jsonEncode({
          'Identity': 'rid',
          'Name': 'AGLC Room 101 Group Study Space (First Floor)',
          'Description': null,
          'ImageUri': null,
          'Properties': [
            {
              'Identity': 'p1',
              'Name': 'Study Room Name',
              'DisplayName': 'Study Room Name',
              'Value': 'AGLC Room 101',
              'ValueType': 'text',
            },
            {
              'Identity': 'p2',
              'Name': 'Capacity',
              'DisplayName': 'Capacity',
              'Value': 6,
              'ValueType': 'number',
            },
          ],
        }),
      ),
    );

    final detail = await client.resourceDetail('bt', 'rid');

    expect(detail.capacity, 6);
    expect(detail.properties.first.label, 'Study Room Name');
    expect(adapter.requests.single.uri.path, contains('/api/BookingTypes/bt/Resources/rid'));
  });

  test('property label falls back to name', () async {
    adapter.enqueue(
      FakeResponse(
        200,
        body: jsonEncode({
          'Identity': 'rid',
          'Name': 'Room',
          'Properties': [
            {
              'Identity': 'p1',
              'Name': 'Capacity',
              'DisplayName': null,
              'Value': 8,
              'ValueType': 'number',
            },
          ],
        }),
      ),
    );

    final detail = await client.resourceDetail('bt', 'rid');
    expect(detail.properties.single.label, 'Capacity');
    expect(detail.capacity, 8);
  });

  test('resourceGroups reads ResourceIdentities', () async {
    adapter.enqueue(
      FakeResponse(
        200,
        body: jsonEncode({
          'Results': [
            {
              'Identity': 'g1',
              'Name': 'Main Library',
              'ResourceIdentities': [
                {'Identity': 'r2', 'Name': 'B'},
                {'Identity': 'r1', 'Name': 'A'},
              ],
            },
          ],
          'TotalPages': 1,
          'CurrentPage': 1,
        }),
      ),
    );

    final groups = await client.resourceGroups('bt');

    expect(groups.single.name, 'Main Library');
    expect(groups.single.resourceIds, ['r2', 'r1']);
  });

  test('allResources pages until a short page', () async {
    List<Map<String, Object?>> page(int from, int count) => [
          for (var i = from; i < from + count; i++)
            {'Identity': 'r$i', 'Name': 'Room $i'},
        ];

    adapter.enqueue(
      FakeResponse(200, body: jsonEncode({'Resources': page(0, 50)})),
    );
    adapter.enqueue(
      FakeResponse(200, body: jsonEncode({'Resources': page(50, 3)})),
    );

    final resources = await client.allResources('bt');

    expect(resources.length, 53);
    expect(adapter.requests.length, 2);
    final secondBody = bodyAt(1);
    final loaded = secondBody['LoadedIdentities']! as List;
    expect(loaded.length, 50);
    expect(secondBody['ItemsPerPage'], 50);
  });

  test('booking reads a single request', () async {
    adapter.enqueue(
      FakeResponse(
        200,
        body: jsonEncode({
          'Identity': 'b1',
          'Reference': 'RB-1',
          'Status': 'Accepted',
          'StartDateTime': '2026-12-07T19:00:00+00:00',
          'EndDateTime': '2026-12-07T20:00:00+00:00',
          'CanCancel': true,
          'Occurrences': [],
          'Resources': [],
        }),
      ),
    );

    final booking = await client.booking('b1');

    expect(booking.identity, 'b1');
    expect(booking.canCancel, isTrue);
    expect(booking.start, DateTime.utc(2026, 12, 7, 19));
  });

  group('per-room requests give up after 10 s', () {
    test('busyTimes', () async {
      adapter.enqueue(const FakeResponse(200, body: '[]'));

      await client.busyTimes(
        'bt',
        'rid',
        DateTime.utc(2026, 12, 7),
        DateTime.utc(2026, 12, 8),
      );

      expect(
        adapter.requests.single.receiveTimeout,
        const Duration(seconds: 10),
      );
    });

    test('resourceDetail', () async {
      adapter.enqueue(
        FakeResponse(200, body: jsonEncode({'Identity': 'rid', 'Name': 'R'})),
      );

      await client.resourceDetail('bt', 'rid');

      expect(
        adapter.requests.single.receiveTimeout,
        const Duration(seconds: 10),
      );
    });
  });
}
