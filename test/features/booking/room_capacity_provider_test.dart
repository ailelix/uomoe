import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/core/auth/resource_booker/rb_config.dart';
import 'package:uomoe/core/common/error_mapping.dart';
import 'package:uomoe/core/resource_booker/rb_http.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/booking/booking_providers.dart';
import 'package:uomoe/features/booking/room_capacity_cache.dart';

import '../../support/fake_http_adapter.dart';

void main() {
  late FakeHttpAdapter adapter;
  late SharedPreferences prefs;

  setUp(() async {
    adapter = FakeHttpAdapter();
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  ProviderContainer container() {
    final dio = Dio()..httpClientAdapter = adapter;
    dio.interceptors.add(ErrorMappingInterceptor(Service.resourceBooker));
    final client = RbClient(
      RbHttp(
        dio: dio,
        config: () async => RbConfig(
          apiBase: Uri.parse('https://api.example/api/'),
          clientId: 'c',
          authorizeUrl: Uri.parse('https://auth.example/issue/oauth'),
          redirectUrl: Uri.parse(rbSiteOrigin),
        ),
      ),
    );
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        rbClientProvider.overrideWithValue(client),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  String detail(int capacity) => jsonEncode({
    'Identity': 'rid',
    'Name': 'Room',
    'Properties': [
      {'Name': 'Capacity', 'Value': capacity},
    ],
  });

  test('a cached capacity needs no request', () async {
    await RoomCapacityCache(prefs).write('rid', 6);

    final capacity = await container().read(
      roomCapacityProvider(('bt', 'rid')).future,
    );

    expect(capacity, 6);
    expect(adapter.requests, isEmpty);
  });

  test('a fetched capacity is remembered on disk', () async {
    adapter.enqueue(FakeResponse(200, body: detail(8)));

    final capacity = await container().read(
      roomCapacityProvider(('bt', 'rid')).future,
    );

    expect(capacity, 8);
    expect(RoomCapacityCache(prefs).read('rid')?.capacity, 8);
  });

  test('a timed-out capacity request is tried once more', () async {
    adapter
      ..enqueueError(DioExceptionType.receiveTimeout)
      ..enqueue(FakeResponse(200, body: detail(4)));

    final capacity = await container().read(
      roomCapacityProvider(('bt', 'rid')).future,
    );

    expect(capacity, 4);
    expect(adapter.requests, hasLength(2));
  });
}
