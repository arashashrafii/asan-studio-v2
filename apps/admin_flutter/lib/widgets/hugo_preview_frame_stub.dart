import 'dart:typed_data';

import 'package:flutter/widgets.dart';

class HugoPreviewFrame extends StatelessWidget {
  final Map<String, Uint8List> files;

  const HugoPreviewFrame({super.key, required this.files});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
