import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/common/error_mapping.dart';
import 'package:uomoe/core/common/errors.dart';
import 'package:uomoe/core/common/service.dart';

void main() {
  final req = RequestOptions(path: '/test');

  DioException makeException(
    DioExceptionType type, {
    int? status,
    Object? data,
    Object? error,
  }) {
    return DioException(
      requestOptions: req,
      type: type,
      error: error,
      response: status == null
          ? null
          : Response(requestOptions: req, statusCode: status, data: data),
    );
  }

  group('mapDioException', () {
    test('maps connection and timeout errors to OfflineException', () {
      for (final type in [
        DioExceptionType.connectionError,
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
      ]) {
        expect(
          mapDioException(makeException(type), Service.canvas),
          isA<OfflineException>(),
        );
      }
    });

    test('maps 5xx badResponse to ServiceFailureException', () {
      final mapped = mapDioException(
        makeException(DioExceptionType.badResponse, status: 503),
        Service.canvas,
      );
      expect(mapped, isA<ServiceFailureException>());
    });

    test('maps 401 badResponse to NeedsLoginException for the service', () {
      final mapped = mapDioException(
        makeException(DioExceptionType.badResponse, status: 401),
        Service.resourceBooker,
      );
      expect(
        mapped,
        isA<NeedsLoginException>().having(
          (e) => e.service,
          'service',
          Service.resourceBooker,
        ),
      );
    });

    test('extracts Canvas errors[0].message for 422', () {
      final mapped = mapDioException(
        makeException(
          DioExceptionType.badResponse,
          status: 422,
          data: {
            'errors': [
              {'message': 'Booking clashes'},
            ],
          },
        ),
        Service.canvas,
      );
      expect(
        mapped,
        isA<ServerRejectedException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.reason, 'reason', 'Booking clashes'),
      );
    });

    test('extracts Scientia ExceptionMessage for 400', () {
      final mapped = mapDioException(
        makeException(
          DioExceptionType.badResponse,
          status: 400,
          data: '{"ExceptionMessage":"Max bookings reached"}',
        ),
        Service.resourceBooker,
      );
      expect(
        mapped,
        isA<ServerRejectedException>()
            .having((e) => e.statusCode, 'statusCode', 400)
            .having((e) => e.reason, 'reason', 'Max bookings reached'),
      );
    });

    test('extracts plain-text body for 409', () {
      final mapped = mapDioException(
        makeException(
          DioExceptionType.badResponse,
          status: 409,
          data: '  nope  ',
        ),
        Service.canvas,
      );
      expect(
        mapped,
        isA<ServerRejectedException>()
            .having((e) => e.statusCode, 'statusCode', 409)
            .having((e) => e.reason, 'reason', 'nope'),
      );
    });

    test('maps FormatException wrapped in DioException.unknown to ServiceFailureException', () {
      final mapped = mapDioException(
        makeException(
          DioExceptionType.unknown,
          error: const FormatException('bad json'),
        ),
        Service.canvas,
      );
      expect(mapped, isA<ServiceFailureException>());
    });

    test('preserves an already-mapped CoreException on DioException.error', () {
      const existing = NeedsLoginException(Service.canvas);
      final mapped = mapDioException(
        makeException(DioExceptionType.unknown, error: existing),
        Service.resourceBooker,
      );
      expect(mapped, same(existing));
    });
  });

  group('unwrapCoreException', () {
    test('returns CoreException directly or from DioException.error', () {
      const err = OfflineException();
      expect(unwrapCoreException(err), same(err));
      expect(
        unwrapCoreException(DioException(requestOptions: req, error: err)),
        same(err),
      );
      expect(
        unwrapCoreException(const FormatException('oops')),
        isA<ServiceFailureException>(),
      );
    });
  });
}
