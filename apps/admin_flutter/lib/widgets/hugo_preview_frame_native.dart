import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';

/// Unified native Hugo viewer serving the compiled Hugo files in-memory
/// over an ephemeral loopback HTTP server inside a WebView (mobile/macOS)
/// or local browser launcher (Linux/Windows desktop).
class HugoPreviewFrame extends StatefulWidget {
  final Map<String, Uint8List> files;

  const HugoPreviewFrame({super.key, required this.files});

  @override
  State<HugoPreviewFrame> createState() => _HugoPreviewFrameState();
}

class _HugoPreviewFrameState extends State<HugoPreviewFrame> {
  HttpServer? _server;
  WebViewController? _webViewController;
  String? _baseUrl;
  String? _error;

  bool get _hasWebView => WebViewPlatform.instance != null;
  bool get _isTest => Platform.environment.containsKey('FLUTTER_TEST');

  @override
  void initState() {
    super.initState();
    _startPreviewServer();
  }

  @override
  void didUpdateWidget(covariant HugoPreviewFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.files, widget.files)) {
      final ctrl = _webViewController;
      final url = _baseUrl;
      if (ctrl != null && url != null) {
        unawaited(ctrl.loadRequest(Uri.parse(url)));
      }
    }
  }

  @override
  void dispose() {
    unawaited(_server?.close(force: true));
    _server = null;
    super.dispose();
  }

  Future<void> _startPreviewServer() async {
    if (_isTest && !_hasWebView) return;
    try {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      if (!mounted) {
        await server.close(force: true);
        return;
      }
      _server = server;
      server.listen(_handleRequest);
      final url = 'http://127.0.0.1:${server.port}/';
      WebViewController? controller;
      if (_hasWebView) {
        controller = WebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..loadRequest(Uri.parse(url));
      }
      if (!mounted) return;
      setState(() {
        _baseUrl = url;
        _webViewController = controller;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  void _handleRequest(HttpRequest request) {
    final files = widget.files;
    final rawPath = Uri.decodeComponent(request.uri.path);
    final trimmed = rawPath.replaceFirst(RegExp(r'^/+'), '');
    String? matchedKey;

    if (trimmed.isEmpty) {
      if (files.containsKey('index.html')) matchedKey = 'index.html';
    } else if (files.containsKey(trimmed)) {
      matchedKey = trimmed;
    } else {
      final withIndex = '${trimmed.replaceAll(RegExp(r'/+$'), '')}/index.html';
      if (files.containsKey(withIndex)) matchedKey = withIndex;
    }

    if (matchedKey == null) {
      final notFound = files['404.html'];
      request.response.statusCode = HttpStatus.notFound;
      if (notFound != null) {
        request.response.headers.contentType = ContentType.html;
        request.response.add(notFound);
      }
      unawaited(request.response.close());
      return;
    }

    final bytes = files[matchedKey]!;
    request.response.statusCode = HttpStatus.ok;
    request.response.headers.set('Content-Type', _mimeType(matchedKey));
    request.response.headers.set('Cache-Control', 'no-store');
    request.response.add(bytes);
    unawaited(request.response.close());
  }

  static String _mimeType(String path) {
    final ext = path.split('.').last.toLowerCase();
    return switch (ext) {
      'html' => 'text/html; charset=utf-8',
      'css' => 'text/css; charset=utf-8',
      'js' => 'application/javascript; charset=utf-8',
      'json' => 'application/json; charset=utf-8',
      'svg' => 'image/svg+xml',
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'ico' => 'image/x-icon',
      'woff' => 'font/woff',
      'woff2' => 'font/woff2',
      'xml' => 'application/xml; charset=utf-8',
      'txt' => 'text/plain; charset=utf-8',
      _ => 'application/octet-stream',
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(StudioSpacing.xl),
          child: Text(l10n.tf('preview.hugoError', {'error': '$_error'})),
        ),
      );
    }

    final ctrl = _webViewController;
    if (ctrl != null) {
      return WebViewWidget(controller: ctrl);
    }

    if (!_isTest && _baseUrl == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final htmlRoutes = widget.files.keys
        .where((k) => k.endsWith('index.html'))
        .map((k) => k == 'index.html' ? '/' : '/${k.substring(0, k.length - 'index.html'.length)}')
        .toList()
      ..sort();
    final indexBytes = widget.files['index.html'];
    final indexTitleMatch = indexBytes == null
        ? null
        : RegExp(r'<title>([^<]+)</title>').firstMatch(utf8.decode(indexBytes, allowMalformed: true));
    final theme = Theme.of(context);

    return Container(
      color: theme.colorScheme.surfaceContainerLow,
      padding: const EdgeInsets.all(StudioSpacing.xl),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(StudioSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    indexTitleMatch?.group(1) ?? l10n.t('preview.title'),
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: StudioSpacing.sm),
                  Text(
                    'Hugo (${l10n.tf('preview.buildSummary', {'files': widget.files.length, 'routes': htmlRoutes.length})}).',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (_baseUrl != null) ...[
                    const SizedBox(height: StudioSpacing.lg),
                    FilledButton.icon(
                      onPressed: () => launchUrl(Uri.parse(_baseUrl!)),
                      icon: const Icon(Icons.open_in_browser_rounded),
                      label: Text(l10n.t('preview.openFullscreen')),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
