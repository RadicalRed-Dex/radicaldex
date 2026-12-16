import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/services/api.dart';

void main() {
  final request = RequestOptions(path: '/data.json');

  test('connection failures are not reported', () {
    expect(Api.isNetworkFailure(TimeoutException('slow')), isTrue);
    expect(
      Api.isNetworkFailure(
        DioException.connectionError(requestOptions: request, reason: 'down'),
      ),
      isTrue,
    );
  });

  test('a refused TLS certificate is reported', () {
    // Dio wraps the HandshakeException of dart:io in an unknown error.
    final refused = DioException(
      requestOptions: request,
      error: const HandshakeException('CERTIFICATE_VERIFY_FAILED'),
    );
    expect(refused.type, DioExceptionType.unknown);
    expect(Api.isNetworkFailure(refused), isFalse);
    expect(
      Api.isNetworkFailure(
        DioException.badCertificate(requestOptions: request),
      ),
      isFalse,
    );
  });

  test('a server error is reported', () {
    expect(
      Api.isNetworkFailure(
        DioException.badResponse(
          statusCode: 500,
          requestOptions: request,
          response: Response(requestOptions: request, statusCode: 500),
        ),
      ),
      isFalse,
    );
  });
}
