import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import 'api_client.dart';
import 'github_oauth_web_stub.dart'
    if (dart.library.js_interop) 'github_oauth_web.dart'
    as gh_web;

class GitHubOAuthStatus {
  final bool configured;
  final String? callbackUrl;

  const GitHubOAuthStatus({
    required this.configured,
    this.callbackUrl,
  });

  factory GitHubOAuthStatus.fromJson(Map<String, dynamic> json) {
    return GitHubOAuthStatus(
      configured: json['configured'] == true,
      callbackUrl: (json['callbackUrl'] as String?)?.trim(),
    );
  }
}

class GitHubOAuthResult {
  final String accessToken;
  final String username;

  const GitHubOAuthResult({
    required this.accessToken,
    required this.username,
  });
}

class GitHubOAuthService {
  final http.Client _http;
  final Uri _baseUri;

  GitHubOAuthService({http.Client? httpClient, Uri? baseUri})
      : _http = httpClient ?? http.Client(),
        _baseUri = baseUri ?? Uri.base;

  Uri _endpoint(String path) => _baseUri.resolve(path);

  Future<GitHubOAuthStatus> getStatus() async {
    try {
      final resp = await _http
          .get(
            _endpoint('/api/github-oauth/status'),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
        if (decoded is Map<String, dynamic>) {
          return GitHubOAuthStatus.fromJson(decoded);
        }
      }
    } catch (_) {}
    return const GitHubOAuthStatus(configured: false);
  }

  Future<GitHubOAuthResult> connectWithPopup() async {
    if (!kIsWeb) {
      throw const ApiException(
        'Browser GitHub OAuth sign-in is only supported on Web.',
      );
    }

    // Open blank popup synchronously during user click gesture so browsers allow it.
    gh_web.prepareGitHubAuthorization();
    try {
      final urlResp = await _http
          .get(
            _endpoint('/api/github-oauth/url'),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 15));
      final urlBody = jsonDecode(utf8.decode(urlResp.bodyBytes));
      if (urlResp.statusCode < 200 || urlResp.statusCode >= 300) {
        final err = urlBody is Map<String, dynamic>
            ? (urlBody['error'] as String?)
            : null;
        throw ApiException(
          err ?? 'GitHub OAuth is not available (HTTP ${urlResp.statusCode}).',
          statusCode: urlResp.statusCode,
        );
      }
      if (urlBody is! Map<String, dynamic>) {
        throw const ApiException('Invalid GitHub OAuth URL response.');
      }
      final authUrl = (urlBody['url'] as String? ?? '').trim();
      final state = (urlBody['state'] as String? ?? '').trim();
      if (authUrl.isEmpty || state.isEmpty) {
        throw const ApiException('Incomplete GitHub OAuth authorization URL.');
      }

      final sessionCode = await gh_web.launchGitHubAuthorization(
        authUrl: authUrl,
        expectedState: state,
      );

      final exchangeResp = await _http
          .post(
            _endpoint('/api/github-oauth/exchange'),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'sessionCode': sessionCode,
              'state': state,
            }),
          )
          .timeout(const Duration(seconds: 20));
      final exchangeBody = jsonDecode(utf8.decode(exchangeResp.bodyBytes));
      if (exchangeResp.statusCode < 200 || exchangeResp.statusCode >= 300) {
        final err = exchangeBody is Map<String, dynamic>
            ? (exchangeBody['error'] as String?)
            : null;
        throw ApiException(
          err ?? 'Failed to complete GitHub sign-in.',
          statusCode: exchangeResp.statusCode,
        );
      }
      if (exchangeBody is! Map<String, dynamic>) {
        throw const ApiException('Invalid GitHub OAuth exchange response.');
      }
      final accessToken = (exchangeBody['accessToken'] as String? ?? '').trim();
      final username = (exchangeBody['username'] as String? ?? '').trim();
      if (accessToken.isEmpty || username.isEmpty) {
        throw const ApiException(
          'GitHub OAuth succeeded without returning an account token.',
        );
      }
      return GitHubOAuthResult(accessToken: accessToken, username: username);
    } catch (_) {
      gh_web.cancelGitHubAuthorization();
      rethrow;
    }
  }
}
