import 'dart:async';
import 'dart:convert';

import 'package:asan_studio/services/api_client.dart';
import 'package:asan_studio/services/github_oauth_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(Map<String, Object?> body, [int status = 200]) =>
    http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'bundled public client id enables Device Flow without build config',
    () async {
      final service = GitHubOAuthService(
        baseUri: Uri.parse('file:///app/'),
        httpClient: MockClient((_) async => http.Response('{}', 404)),
      );
      final status = await service.getStatus();
      expect(status.configured, isTrue);
    },
  );

  test('refresh rotates token pair without a client secret', () async {
    final now = DateTime.utc(2026, 12, 13);
    final service = GitHubOAuthService(
      deviceClientId: 'test-client',
      now: () => now,
      httpClient: MockClient((request) async {
        expect(
          request.url,
          Uri.https('github.com', '/login/oauth/access_token'),
        );
        expect(request.bodyFields, {
          'client_id': 'test-client',
          'grant_type': 'refresh_token',
          'refresh_token': 'old-refresh',
        });
        return _json({
          'access_token': 'new-access',
          'refresh_token': 'new-refresh',
          'expires_in': 3600,
          'refresh_token_expires_in': 7200,
        });
      }),
    );
    final result = await service.refreshDeviceToken('old-refresh');
    final restored = GitHubTokenPair.fromStorage(
      jsonDecode(result.encode()) as Map<String, dynamic>,
    );
    expect(restored.accessToken, 'new-access');
    expect(restored.refreshToken, 'new-refresh');
    expect(restored.expiresAt, now.add(const Duration(hours: 1)));
    expect(restored.refreshExpiresAt, now.add(const Duration(hours: 2)));
  });

  group('native GitHub Device Flow', () {
    test('DNS failure during polling retries the same device code', () async {
      var codes = 0;
      var polls = 0;
      final waits = <Duration>[];
      final service = GitHubOAuthService(
        baseUri: Uri.parse('file:///app/'),
        wait: (duration) async => waits.add(duration),
        httpClient: MockClient((request) async {
          if (request.url.path == '/login/device/code') {
            codes++;
            return _json({
              'device_code': 'device',
              'user_code': 'CODE',
              'verification_uri': 'https://github.com/login/device',
              'expires_in': 900,
              'interval': 5,
            });
          }
          if (request.url.path == '/login/oauth/access_token') {
            expect(Uri.splitQueryString(request.body)['device_code'], 'device');
            polls++;
            if (polls <= 2) {
              throw http.ClientException(
                "SocketException: Failed host lookup: 'github.com'",
                request.url,
              );
            }
            return _json({'access_token': 'synthetic-token'});
          }
          if (request.url.path == '/user') return _json({'login': 'test-user'});
          fail('Unexpected request');
        }),
      );
      final result = await service.connect(
        onDeviceAuthorization: (_) async => true,
      );
      expect(result.username, 'test-user');
      expect(codes, 1);
      expect(polls, 3);
      expect(waits, List.filled(3, const Duration(seconds: 5)));
    });

    test(
      'persistent DNS failure ends safely; next sign-in can succeed',
      () async {
        var polls = 0;
        var available = false;
        final service = GitHubOAuthService(
          baseUri: Uri.parse('file:///app/'),
          wait: (_) async {},
          httpClient: MockClient((request) async {
            if (request.url.path == '/login/device/code') {
              return _json({
                'device_code': 'device',
                'user_code': 'CODE',
                'verification_uri': 'https://github.com/login/device',
                'expires_in': 900,
                'interval': 5,
              });
            }
            if (request.url.path == '/login/oauth/access_token') {
              polls++;
              if (!available) {
                throw http.ClientException(
                  'No address associated with hostname; sensitive-details',
                  request.url,
                );
              }
              return _json({'access_token': 'synthetic-token'});
            }
            return _json({'login': 'test-user'});
          }),
        );
        await expectLater(
          service.connect(onDeviceAuthorization: (_) async => true),
          throwsA(
            isA<ApiException>().having(
              (error) => error.message,
              'safe message',
              githubSignInNetworkError,
            ),
          ),
        );
        expect(polls, 4);
        available = true;
        expect(
          (await service.connect(onDeviceAuthorization: (_) async => true))
              .username,
          'test-user',
        );
        expect(polls, 5);
      },
    );

    test(
      'file-based native entry uses public client id and respects slow_down interval',
      () async {
        final waits = <Duration>[];
        final requests = <http.Request>[];
        var poll = 0;
        final service = GitHubOAuthService(
          baseUri: Uri.parse('file:///data/app/flutter_assets/'),
          deviceClientId: 'public-client-placeholder',
          wait: (duration) async => waits.add(duration),
          httpClient: MockClient((request) async {
            requests.add(request);
            if (request.url == Uri.https('github.com', '/login/device/code')) {
              return _json({
                'device_code': 'mock-device-secret',
                'user_code': 'ABCD-EFGH',
                'verification_uri': 'https://github.com/login/device',
                'expires_in': 900,
                'interval': 5,
              });
            }
            if (request.url ==
                Uri.https('github.com', '/login/oauth/access_token')) {
              poll++;
              return switch (poll) {
                1 => _json({'error': 'authorization_pending'}),
                2 => _json({'error': 'slow_down', 'interval': 10}),
                3 => _json({'error': 'authorization_pending'}),
                _ => _json({'access_token': 'mock-access-token'}),
              };
            }
            if (request.url == Uri.https('api.github.com', '/user')) {
              expect(
                request.headers['authorization'],
                'Bearer mock-access-token',
              );
              return _json({'login': 'mock-user'});
            }
            fail('Unexpected request: ${request.url}');
          }),
        );

        expect((await service.getStatus()).configured, isTrue);
        expect(
          requests,
          isEmpty,
          reason: 'native status must not resolve Uri.base against a gateway',
        );
        final result = await service.connect(
          onDeviceAuthorization: (authorization) async {
            expect(authorization.userCode, 'ABCD-EFGH');
            expect(
              authorization.verificationUri,
              'https://github.com/login/device',
            );
            return true;
          },
        );

        expect(result.username, 'mock-user');
        expect(result.accessToken, 'mock-access-token');
        final codeRequest = requests.first;
        expect(codeRequest.url, Uri.https('github.com', '/login/device/code'));
        expect(Uri.splitQueryString(codeRequest.body), {
          'client_id': 'public-client-placeholder',
          'scope': 'offline_access',
        });
        expect(codeRequest.body, isNot(contains('client_secret')));
        final pollRequest = requests[1];
        expect(Uri.splitQueryString(pollRequest.body), {
          'client_id': 'public-client-placeholder',
          'device_code': 'mock-device-secret',
          'grant_type': 'urn:ietf:params:oauth:grant-type:device_code',
        });
        expect(waits, [
          const Duration(seconds: 5),
          const Duration(seconds: 5),
          const Duration(seconds: 10),
          const Duration(seconds: 10),
        ]);
      },
    );

    test(
      'denial and cancellation stop polling; the same service can reconnect',
      () async {
        var authorizationCount = 0;
        var pollCount = 0;
        final service = GitHubOAuthService(
          baseUri: Uri.parse('file:///app/'),
          deviceClientId: 'public-client-placeholder',
          wait: (_) async {},
          httpClient: MockClient((request) async {
            if (request.url.path == '/login/device/code') {
              authorizationCount++;
              return _json({
                'device_code': 'device-$authorizationCount',
                'user_code': 'CODE-$authorizationCount',
                'verification_uri': 'https://github.com/login/device',
                'expires_in': 900,
                'interval': 1,
              });
            }
            if (request.url.path == '/login/oauth/access_token') {
              pollCount++;
              if (pollCount == 1) return _json({'error': 'access_denied'});
              return _json({'access_token': 'reconnected-token'});
            }
            if (request.url.path == '/user') {
              return _json({'login': 'reconnected-user'});
            }
            fail('Unexpected request: ${request.url}');
          }),
        );

        await expectLater(
          service.connect(onDeviceAuthorization: (_) async => true),
          throwsA(
            isA<ApiException>().having(
              (error) => error.message,
              'message',
              contains('denied or cancelled'),
            ),
          ),
        );
        expect(pollCount, 1);

        await expectLater(
          service.connect(onDeviceAuthorization: (_) async => false),
          throwsA(
            isA<ApiException>().having(
              (error) => error.message,
              'message',
              contains('cancelled'),
            ),
          ),
        );
        expect(
          pollCount,
          1,
          reason: 'user cancellation must stop before polling',
        );

        final reconnected = await service.connect(
          onDeviceAuthorization: (_) async => true,
        );
        expect(reconnected.username, 'reconnected-user');
        expect(authorizationCount, 3);
      },
    );

    test(
      'missing build-time client id gives an actionable setup error',
      () async {
        final service = GitHubOAuthService(
          baseUri: Uri.parse('file:///app/'),
          deviceClientId: '',
          httpClient: MockClient((_) async => fail('must not access network')),
        );
        await expectLater(
          service.connect(onDeviceAuthorization: (_) async => true),
          throwsA(
            isA<ApiException>().having(
              (error) => error.message,
              'message',
              allOf(
                contains('Device Flow'),
                contains('GITHUB_OAUTH_CLIENT_ID'),
              ),
            ),
          ),
        );
      },
    );

    test('user wait counts against the device-code expiry', () async {
      var now = DateTime.utc(2026, 1, 1);
      var tokenRequests = 0;
      final service = GitHubOAuthService(
        baseUri: Uri.parse('file:///app/'),
        deviceClientId: 'public-client-placeholder',
        now: () => now,
        wait: (_) async {},
        httpClient: MockClient((request) async {
          if (request.url.path == '/login/device/code') {
            return _json({
              'device_code': 'mock-device-code',
              'user_code': 'ABCD-EFGH',
              'verification_uri': 'https://github.com/login/device',
              'expires_in': 10,
              'interval': 1,
            });
          }
          if (request.url.path == '/login/oauth/access_token') {
            tokenRequests++;
            return _json({'access_token': 'must-not-be-adopted'});
          }
          fail('Unexpected request: ${request.url}');
        }),
      );

      await expectLater(
        service.connect(
          onDeviceAuthorization: (_) async {
            now = now.add(const Duration(seconds: 11));
            return true;
          },
        ),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            contains('expired'),
          ),
        ),
      );
      expect(tokenRequests, 0);
    });

    test('cancellation during token polling discards a late token', () async {
      late GitHubOAuthService service;
      var tokenRequests = 0;
      service = GitHubOAuthService(
        baseUri: Uri.parse('file:///app/'),
        deviceClientId: 'public-client-placeholder',
        wait: (_) async {},
        httpClient: MockClient((request) async {
          if (request.url.path == '/login/device/code') {
            return _json({
              'device_code': 'mock-device-code',
              'user_code': 'ABCD-EFGH',
              'verification_uri': 'https://github.com/login/device',
              'expires_in': 900,
              'interval': 1,
            });
          }
          if (request.url.path == '/login/oauth/access_token') {
            tokenRequests++;
            unawaited(service.cancelPendingAuthorization());
            return _json({'access_token': 'must-not-be-adopted'});
          }
          if (request.url.path == '/user') {
            fail('Cancelled flow must not fetch or adopt the user token');
          }
          fail('Unexpected request: ${request.url}');
        }),
      );

      await expectLater(
        service.connect(onDeviceAuthorization: (_) async => true),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            contains('cancelled'),
          ),
        ),
      );
      expect(tokenRequests, 1);
    });

    test(
      'rejects duplicate native authorization attempts without replacing cancellation state',
      () async {
        final delayedDeviceResponse = Completer<http.Response>();
        final service = GitHubOAuthService(
          baseUri: Uri.parse('file:///app/'),
          deviceClientId: 'public-client-placeholder',
          httpClient: MockClient((request) async {
            if (request.url.path == '/login/device/code') {
              return delayedDeviceResponse.future;
            }
            fail('Unexpected request: ${request.url}');
          }),
        );

        final first = service.connect(
          onDeviceAuthorization: (_) async => false,
        );
        await Future<void>.delayed(Duration.zero);
        await expectLater(
          service.connect(onDeviceAuthorization: (_) async => true),
          throwsA(
            isA<ApiException>().having(
              (error) => error.message,
              'message',
              contains('already in progress'),
            ),
          ),
        );
        delayedDeviceResponse.complete(
          _json({
            'device_code': 'mock-device-code',
            'user_code': 'ABCD-EFGH',
            'verification_uri': 'https://github.com/login/device',
            'expires_in': 900,
            'interval': 1,
          }),
        );
        await expectLater(
          first,
          throwsA(
            isA<ApiException>().having(
              (error) => error.message,
              'message',
              contains('cancelled'),
            ),
          ),
        );
      },
    );
  });
}
