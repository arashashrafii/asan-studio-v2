import '../core/i18n/studio_localizations.dart';
import '../services/github_pages_publisher.dart';
import '../services/api_client.dart';

/// Translate repository API failures without exposing response bodies,
/// transport diagnostics, request URLs or credentials.
String? githubRequestErrorMessage(StudioLocalizations l10n, Object error) {
  if (error is! GitHubRequestException) {
    if (error is FormatException ||
        (error is ApiException &&
            (error.message.startsWith('GitHub redirected the request') ||
                error.message == 'Invalid GitHub API response format.' ||
                error.message == 'Invalid GitHub list response format.'))) {
      // Decoders may include response text and the existing redirect guard
      // may include an untrusted hostname; keep those details out of the UI.
      return l10n.t('github.repositoryInvalidResponse');
    }
    return null;
  }
  return switch (error.failure) {
    GitHubRequestFailure.dns => l10n.t('github.repositoryDnsError'),
    GitHubRequestFailure.connection => l10n.t('github.repositoryNetworkError'),
    GitHubRequestFailure.timeout => l10n.t('github.repositoryTimeoutError'),
    GitHubRequestFailure.http =>
      error.rateLimited
          ? l10n.t('github.repositoryRateLimitError')
          : error.statusCode == 401 ||
                error.statusCode == 403 ||
                error.statusCode == 404
          ? l10n.t('themeImport.privateRepoAccessError')
          : l10n.tf('github.repositoryHttpError', {'status': error.statusCode}),
  };
}
