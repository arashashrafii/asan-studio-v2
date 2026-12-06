import 'dart:convert';

import 'package:web/web.dart' as web;

const _storageKey = 'asan-studio.remembered-host-connections';
const _localHosts = {'localhost', '127.0.0.1', '[::1]', '::1'};
final _tabSecrets = <String, String>{};

bool get _isLocal => _localHosts.contains(web.window.location.hostname);

Map<String, String> _savedSecrets() {
  final raw = web.window.localStorage.getItem(_storageKey);
  if (raw == null) return {};
  try {
    return Map<String, String>.from(jsonDecode(raw) as Map);
  } on FormatException {
    return {};
  } on TypeError {
    return {};
  }
}

String? readHostSecret(String key) {
  if (!_isLocal || _tabSecrets.containsKey(key)) return _tabSecrets[key];
  try {
    return _savedSecrets()[key];
  } on Object {
    return null;
  }
}

void writeHostSecret(String key, String value) {
  if (_isLocal) {
    try {
      final saved = _savedSecrets()..[key] = value;
      web.window.localStorage.setItem(_storageKey, jsonEncode(saved));
      _tabSecrets.remove(key);
      return;
    } on Object {
      // A browser that blocks storage can still connect for this tab.
    }
  }
  _tabSecrets[key] = value;
}

void deleteHostSecret(String key) {
  _tabSecrets.remove(key);
  if (!_isLocal) return;
  try {
    final saved = _savedSecrets();
    if (saved.remove(key) == null) return;
    if (saved.isEmpty) {
      web.window.localStorage.removeItem(_storageKey);
    } else {
      web.window.localStorage.setItem(_storageKey, jsonEncode(saved));
    }
  } on Object {
    // Ignore storage access errors in restricted browser contexts.
  }
}
