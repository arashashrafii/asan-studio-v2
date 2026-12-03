import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

@JS('asanMountHugoPreview')
external JSFunction _mount(
  web.HTMLIFrameElement iframe,
  JSArray<JSArray<JSAny>> files,
);

class HugoPreviewFrame extends StatefulWidget {
  final Map<String, Uint8List> files;

  const HugoPreviewFrame({super.key, required this.files});

  @override
  State<HugoPreviewFrame> createState() => _HugoPreviewFrameState();
}

class _HugoPreviewFrameState extends State<HugoPreviewFrame> {
  web.HTMLIFrameElement? _iframe;
  JSFunction? _unmount;

  void _showFiles() {
    final iframe = _iframe;
    if (iframe == null) return;
    _unmount?.callAsFunction();
    _unmount = _mount(
      iframe,
      [
        for (final entry in widget.files.entries)
          <JSAny>[entry.key.toJS, entry.value.toJS].toJS,
      ].toJS,
    );
  }

  @override
  void didUpdateWidget(covariant HugoPreviewFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.files, widget.files)) _showFiles();
  }

  @override
  void dispose() {
    _unmount?.callAsFunction();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView.fromTagName(
      tagName: 'iframe',
      onElementCreated: (element) {
        final iframe = element as web.HTMLIFrameElement;
        iframe.title = 'پیش‌نمایش Hugo';
        iframe.style
          ..border = 'none'
          ..width = '100%'
          ..height = '100%';
        _iframe = iframe;
        _showFiles();
      },
    );
  }
}
