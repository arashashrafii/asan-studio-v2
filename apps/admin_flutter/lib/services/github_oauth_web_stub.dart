import 'api_client.dart';

void prepareGitHubAuthorization() {
  throw const ApiException(
    'Browser GitHub OAuth popup is only used on Web.',
  );
}

Future<String?> readPendingGitHubSecret(String key) async => null;

Future<void> writePendingGitHubSecret(String key, String value) async {}

Future<void> deletePendingGitHubSecret(String key) async {}

void cancelGitHubAuthorization() {}

Future<String> launchGitHubAuthorization({
  required String authUrl,
  required String expectedState,
}) async {
  throw const ApiException(
    'Browser GitHub OAuth popup is only used on Web.',
  );
}
