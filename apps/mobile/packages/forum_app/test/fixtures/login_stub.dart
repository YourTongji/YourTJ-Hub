import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:image/image.dart' as img;

import 'page_fixtures.dart';

/// Synthetic login options for keyboard, fold and focus tests. No network.
class LoginStubAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions request,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (request.path == '/api/get-captcha') {
      final sample = img.Image(width: 120, height: 44);
      img.fill(sample, color: img.ColorRgb8(240, 243, 249));
      img.drawString(
        sample,
        'DEMO',
        font: img.arial24,
        color: img.ColorRgb8(50, 66, 110),
      );
      return ResponseBody.fromString(
        jsonEncode({
          'code': 0,
          'result': {
            'captchaId': 'local',
            'captchaImg':
                'data:image/png;base64,${base64Encode(img.encodePng(sample))}',
          },
        }),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }
    if (request.path == '/api/auth/passkey/status') {
      return ResponseBody.fromString(
        jsonEncode(<String, Object?>{
          'code': 0,
          'result': <String, Object?>{'enabled': true},
        }),
        200,
        headers: <String, List<String>>{
          Headers.contentTypeHeader: <String>['application/json'],
        },
      );
    }
    if (request.path != '/login') {
      throw StateError('Unexpected auth request: ${request.path}');
    }
    return ResponseBody.fromString(
      jsonEncode(<String, Object?>{
        'component': 'auth.login',
        'props': <String, Object?>{
          'initialMode': 'login',
          'passwordSignupState': 'open',
          'redirectUrl': '/',
          'githubUrl': '',
          'githubReady': false,
          'googleReady': false,
          'appleReady': false,
          'tongjiReady': true,
          'tongjiUrl': '/api/auth/tongji',
          'allowedDomains': <String>[],
          'termsOfServiceEnabled': false,
          'privacyPolicyEnabled': false,
        },
        'layout': minimalLayoutJson(),
        'url': '/login',
        'version': '1',
        'meta': <String, Object?>{'title': 'Login'},
      }),
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>['application/json'],
      },
    );
  }
}
