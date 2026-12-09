import 'api_client.dart';

void prepareGitHubAuthorization() {
  throw const ApiException(
    'Browser GitHub OAuth sign-in is only supported on Web.',
  );
}

void cancelGitHubAuthorization() {}

Future<String> launchGitHubAuthorization({
  required String authUrl,
  required String expectedState,
}) async {
  throw const ApiException(
    'Browser GitHub OAuth sign-in is only supported on Web.',
  );
}
