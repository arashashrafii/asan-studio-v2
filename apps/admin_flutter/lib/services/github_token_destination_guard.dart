import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import 'api_client.dart';

/// Hosts that may receive the locally stored GitHub bearer token.
const Set<String> githubTokenHosts = {
  'raw.githubusercontent.com',
  'api.github.com',
};

/// Hosts a redirect may be followed to. Redirects never carry the bearer
/// token; GitHub content redirects point at signed URLs that do not need it.
const Set<String> githubRedirectHosts = {
  ...githubTokenHosts,
  'objects.githubusercontent.com',
  'media.githubusercontent.com',
};

/// The bearer token may only be sent over HTTPS to a GitHub host on its
/// default port. Plain HTTP or a non-standard port never receives it, even
/// when the host name matches an allowed GitHub host.
bool isAllowedGitHubTokenDestination(Uri uri) =>
    uri.scheme.toLowerCase() == 'https' &&
    uri.port == 443 &&
    githubTokenHosts.contains(uri.host.toLowerCase());

/// A redirect may only be followed to an HTTPS GitHub content host on its
/// default port (still without the bearer token).
bool isAllowedGitHubRedirectDestination(Uri uri) =>
    uri.scheme.toLowerCase() == 'https' &&
    uri.port == 443 &&
    githubRedirectHosts.contains(uri.host.toLowerCase());

bool _sameOrigin(Uri a, Uri b) =>
    a.scheme.toLowerCase() == b.scheme.toLowerCase() &&
    a.host.toLowerCase() == b.host.toLowerCase() &&
    a.port == b.port;

/// HTTP client wrapper that keeps the GitHub bearer token on GitHub hosts.
///
/// The token is stripped before the initial request when the destination is
/// not in [githubTokenHosts]. On non-Web platforms redirects are followed
/// manually: a redirect to a host outside [githubRedirectHosts] is refused
/// and the token is never forwarded across a redirect. On Web, `fetch`
/// cannot expose redirects for manual handling (a manual redirect response
/// is opaque) and the browser itself strips `Authorization` on cross-origin
/// redirects, so requests are delegated and the final URL is checked
/// afterwards instead.
class GitHubTokenDestinationGuard extends http.BaseClient {
  GitHubTokenDestinationGuard(this._inner);

  final http.Client _inner;

  static const _maxRedirects = 5;
  static const _redirectStatuses = {301, 302, 303, 307, 308};

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (!isAllowedGitHubTokenDestination(request.url)) {
      request.headers.remove('authorization');
    }
    if (kIsWeb) {
      final response = await _inner.send(request);
      if (response case http.BaseResponseWithUrl(:final url)) {
        final redirected = !_sameOrigin(url, request.url);
        if (redirected && !isAllowedGitHubRedirectDestination(url)) {
          try {
            await response.stream.drain<void>();
          } catch (_) {}
          throw ApiException(
            'GitHub redirected the request to an untrusted destination '
            '(${url.host}). Refusing to use that response; check the '
            'repository source and try again.',
            statusCode: response.statusCode,
          );
        }
      }
      return response;
    }

    request.followRedirects = false;
    var bodyBytes = await request.finalize().toBytes();
    var url = request.url;
    var method = request.method;
    var headers = Map<String, String>.from(request.headers);
    for (var redirects = 0; ; redirects++) {
      final current = http.Request(method, url)
        ..headers.addAll(headers)
        ..followRedirects = false;
      if (redirects > 0 || !isAllowedGitHubTokenDestination(url)) {
        current.headers.remove('authorization');
      }
      if (bodyBytes.isNotEmpty) current.bodyBytes = bodyBytes;
      final response = await _inner.send(current);
      if (response case http.BaseResponseWithUrl(url: final finalUrl)) {
        if (!_sameOrigin(finalUrl, url) &&
            !isAllowedGitHubRedirectDestination(finalUrl)) {
          try {
            await response.stream.drain<void>();
          } catch (_) {}
          throw ApiException(
            'GitHub redirected the request to an untrusted destination '
            '(${finalUrl.host}). Refusing to use that response; check the '
            'repository source and try again.',
            statusCode: response.statusCode,
          );
        }
      }
      final location = response.headers['location'];
      if (!_redirectStatuses.contains(response.statusCode) ||
          location == null) {
        return response;
      }
      final target = url.resolve(location);
      try {
        await response.stream.drain<void>();
      } catch (_) {}
      if (!isAllowedGitHubRedirectDestination(target)) {
        throw ApiException(
          'GitHub redirected the request to an untrusted destination '
          '(${target.host}). Refusing to follow it; check the repository '
          'source and try again.',
          statusCode: response.statusCode,
        );
      }
      if (redirects >= _maxRedirects) {
        throw ApiException(
          'GitHub redirected the request too many times. Try again later.',
          statusCode: response.statusCode,
        );
      }
      url = target;
      // Never forward the bearer token across a redirect. Header names are
      // matched case-insensitively because this plain map preserves the
      // caller's original casing.
      headers = Map<String, String>.from(headers)
        ..removeWhere((key, _) => key.toLowerCase() == 'authorization');
      if (response.statusCode != 307 && response.statusCode != 308) {
        method = 'GET';
        bodyBytes = Uint8List(0);
        headers.removeWhere(
          (key, _) =>
              key.toLowerCase() == 'content-length' ||
              key.toLowerCase() == 'content-type',
        );
      }
    }
  }

  @override
  void close() => _inner.close();
}
