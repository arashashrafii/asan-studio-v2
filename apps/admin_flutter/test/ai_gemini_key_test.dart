import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:asan_studio/services/ai_assistant_service.dart';
import 'package:asan_studio/services/host_secret_store.dart';

class _MemorySecretStore implements HostSecretStore {
  final Map<String, String> _data = {};

  @override
  Future<void> deleteSecret(String key) async => _data.remove(key);

  @override
  Future<String?> readSecret(String key) async => _data[key];

  @override
  Future<void> writeSecret(String key, String value) async =>
      _data[key] = value;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AiAssistantService personal Gemini key', () {
    test('sends saved key as header and stops after clear', () async {
      final captured = <http.Request>[];
      final client = MockClient((req) async {
        captured.add(req);
        if (req.url.path == '/api/ai/status') {
          return http.Response(
            jsonEncode({'available': true, 'model': 'gemini-4-hydrogen'}),
            200,
          );
        }
        return http.Response(jsonEncode({'reply': 'ok'}), 200);
      });
      final store = _MemorySecretStore();
      final service = AiAssistantService(
        httpClient: client,
        baseUri: Uri.parse('http://localhost:3000'),
        secretStore: store,
      );

      expect(await service.hasGeminiApiKey(), isFalse);
      captured.clear();

      await service.chat(
        messages: const [AiChatMessage(role: 'user', content: 'hi')],
        locale: 'en',
      );
      expect(captured.last.headers['X-Gemini-Api-Key'], isNull);

      await service.saveGeminiApiKey('  test-user-key-123  ');
      expect(service.hasCachedGeminiApiKey, isTrue);
      expect(await store.readSecret('gemini.api_key'), 'test-user-key-123');

      await service.chat(
        messages: const [AiChatMessage(role: 'user', content: 'hi')],
        locale: 'en',
      );
      expect(captured.last.headers['X-Gemini-Api-Key'], 'test-user-key-123');

      final status = await service.getStatus();
      expect(status.available, isTrue);
      expect(captured.last.headers['X-Gemini-Api-Key'], 'test-user-key-123');

      await service.clearGeminiApiKey();
      expect(service.hasCachedGeminiApiKey, isFalse);
      await service.chat(
        messages: const [AiChatMessage(role: 'user', content: 'hi')],
        locale: 'en',
      );
      expect(captured.last.headers['X-Gemini-Api-Key'], isNull);
    });

    test('fresh service instance loads key saved in the same store', () async {
      final store = _MemorySecretStore();
      await store.writeSecret('gemini.api_key', 'persisted-key');

      final service = AiAssistantService(
        httpClient: MockClient(
          (_) async => http.Response('{}', 200),
        ),
        baseUri: Uri.parse('http://localhost:3000'),
        secretStore: store,
      );

      await service.loadGeminiApiKey();
      expect(service.hasCachedGeminiApiKey, isTrue);
    });
  });
}
