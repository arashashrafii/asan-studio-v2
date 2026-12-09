import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asan_studio/services/arvan_cloud_publisher.dart';
import 'package:asan_studio/services/cloudflare_oauth.dart';
import 'package:asan_studio/services/ftp_publisher.dart';
import 'package:asan_studio/services/ftp_transport_io.dart';
import 'package:asan_studio/services/github_pages_publisher.dart';
import 'package:asan_studio/services/host_secret_store.dart';
import 'package:asan_studio/services/incremental_publish.dart';

class _InMemorySecretStore implements HostSecretStore {
  final Map<String, String> values = {};

  @override
  Future<String?> readSecret(String key) async => values[key];

  @override
  Future<void> writeSecret(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> deleteSecret(String key) async {
    values.remove(key);
  }
}

class _FakeFtpTransport implements FtpTransport {
  Map<String, Uint8List> remoteFiles = {};
  final List<String> uploadedPaths = [];
  final List<String> deletedPaths = [];
  int syncCalls = 0;

  @override
  Future<Map<String, String>> readRemoteManifest(FtpCredentials creds) async {
    final bytes = remoteFiles[asanManifestFilename];
    if (bytes == null) return const {};
    return IncrementalPublishHelper.decodeManifestJson(bytes);
  }

  @override
  Future<void> syncDelta({
    required FtpCredentials creds,
    required Map<String, Uint8List> uploadFiles,
    required List<String> deletePaths,
    required String manifestJson,
    void Function(String message)? onProgress,
  }) async {
    syncCalls++;
    for (final entry in uploadFiles.entries) {
      uploadedPaths.add(entry.key);
      remoteFiles[entry.key] = entry.value;
    }
    for (final path in deletePaths) {
      deletedPaths.add(path);
      remoteFiles.remove(path);
    }
    remoteFiles[asanManifestFilename] = Uint8List.fromList(
      utf8.encode(manifestJson),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Zero-config Cloudflare OAuth defaults', () {
    test('CloudflareOAuthSession uses built-in public client defaults', () {
      final session = CloudflareOAuthSession();
      expect(session.configured, isTrue);

      final unconfigured = CloudflareOAuthSession(clientId: '');
      expect(unconfigured.configured, isFalse);
    });
  });

  group('IncrementalPublishHelper', () {
    test('computes git blob SHA-1 and diffs SHA-256 manifests accurately', () {
      final helloBytes = Uint8List.fromList(utf8.encode('hello\n'));
      expect(
        IncrementalPublishHelper.computeGitBlobSha1(helloBytes),
        'ce013625030ba8dba906f756967f9e9ca394464a',
      );

      final v1 = {
        'index.html': Uint8List.fromList(utf8.encode('<h1>v1</h1>')),
        'about.html': Uint8List.fromList(utf8.encode('<p>about</p>')),
        'old.html': Uint8List.fromList(utf8.encode('<p>old</p>')),
      };
      final v1Manifest = IncrementalPublishHelper.computeSha256Manifest(v1);

      final v2 = {
        'index.html': Uint8List.fromList(utf8.encode('<h1>v2</h1>')),
        'about.html': Uint8List.fromList(utf8.encode('<p>about</p>')),
        'new.html': Uint8List.fromList(utf8.encode('<p>new</p>')),
      };
      final plan = IncrementalPublishHelper.diffBySha256(
        nextFiles: v2,
        previousSha256: v1Manifest,
      );

      expect(plan.added, ['new.html']);
      expect(plan.modified, ['index.html']);
      expect(plan.unchanged, ['about.html']);
      expect(plan.deleted, ['old.html']);
      expect(plan.hasChanges, isTrue);
    });

    test('rewrites root-relative HTML links for GitHub Pages subpath sites', () {
      final input = {
        'index.html': Uint8List.fromList(
          utf8.encode(
            '<link rel="stylesheet" href="/assets/atelier.css">'
            '<a href="/about/">About</a>'
            '<img src="https://example.com/a.png">'
            '<a href="/my-repo/contact/">Contact</a>',
          ),
        ),
        'assets/atelier.css': Uint8List.fromList(utf8.encode('body{}')),
      };
      final out = IncrementalPublishHelper.rewriteSubpathLinks(
        input,
        '/my-repo',
      );
      final html = utf8.decode(out['index.html']!);
      expect(html, contains('href="/my-repo/assets/atelier.css"'));
      expect(html, contains('href="/my-repo/about/"'));
      expect(html, contains('src="https://example.com/a.png"'));
      expect(html, contains('href="/my-repo/contact/"'));
    });
  });

  group('GitHubPagesPublisher', () {
    test(
      'creates repo, deploys incrementally (reusing unchanged blobs), and skips empty diffs',
      () async {
        var repoExists = false;
        final storedBlobs = <String, String>{};
        final uploadedBlobPaths = <String>[];
        var commitCount = 0;
        var currentTree = <String, String>{};
        var pagesEnabled = false;
        var publicStatus = 200;
        String? branchHeadSha;

        final mockHttp = MockClient((req) async {
          final path = req.url.path;
          final method = req.method;

          if (method == 'GET' && path == '/user') {
            return http.Response(jsonEncode({'login': 'sara'}), 200);
          }
          if (method == 'GET' && path == '/user/repos') {
            return http.Response(jsonEncode([]), 200);
          }
          if (method == 'GET' && path == '/repos/sara/portfolio') {
            if (!repoExists) {
              return http.Response(jsonEncode({'message': 'Not Found'}), 404);
            }
            return http.Response(
              jsonEncode({'name': 'portfolio', 'default_branch': 'main'}),
              200,
            );
          }
          if (method == 'POST' && path == '/user/repos') {
            repoExists = true;
            return http.Response(
              jsonEncode({'name': 'portfolio', 'default_branch': 'main'}),
              201,
            );
          }
          if (method == 'GET' &&
              path == '/repos/sara/portfolio/git/ref/heads/gh-pages') {
            if (branchHeadSha == null) {
              return http.Response(jsonEncode({'message': 'Not Found'}), 404);
            }
            return http.Response(
              jsonEncode({'object': {'sha': branchHeadSha}}),
              200,
            );
          }
          if (method == 'GET' &&
              path == '/repos/sara/portfolio/git/ref/heads/main') {
            return http.Response(jsonEncode({'message': 'Empty'}), 409);
          }
          if (method == 'PUT' &&
              path == '/repos/sara/portfolio/contents/.nojekyll') {
            branchHeadSha = 'commit-0';
            currentTree = {'.nojekyll': 'e69de29bb2d1d6434b8b29ae775ad8c2e48c5391'};
            return http.Response(
              jsonEncode({'commit': {'sha': branchHeadSha}}),
              201,
            );
          }
          if (method == 'GET' &&
              path.startsWith('/repos/sara/portfolio/git/commits/')) {
            return http.Response(
              jsonEncode({'tree': {'sha': 'tree-$commitCount'}}),
              200,
            );
          }
          if (method == 'GET' &&
              path.startsWith('/repos/sara/portfolio/git/trees/')) {
            return http.Response(
              jsonEncode({
                'tree': [
                  for (final entry in currentTree.entries)
                    {'path': entry.key, 'type': 'blob', 'sha': entry.value},
                ],
              }),
              200,
            );
          }
          if (method == 'POST' && path == '/repos/sara/portfolio/git/blobs') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            final raw = base64Decode(body['content'] as String);
            final blobSha = IncrementalPublishHelper.computeGitBlobSha1(raw);
            storedBlobs[blobSha] = utf8.decode(raw, allowMalformed: true);
            uploadedBlobPaths.add(blobSha);
            return http.Response(jsonEncode({'sha': blobSha}), 201);
          }
          if (method == 'POST' && path == '/repos/sara/portfolio/git/trees') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            final entries = (body['tree'] as List).cast<Map<String, dynamic>>();
            currentTree = {
              for (final item in entries)
                item['path'] as String: item['sha'] as String,
            };
            return http.Response(jsonEncode({'sha': 'new-tree'}), 201);
          }
          if (method == 'POST' && path == '/repos/sara/portfolio/git/commits') {
            commitCount++;
            branchHeadSha = 'commit-$commitCount';
            return http.Response(jsonEncode({'sha': branchHeadSha}), 201);
          }
          if (method == 'PATCH' &&
              path == '/repos/sara/portfolio/git/refs/heads/gh-pages') {
            return http.Response(jsonEncode({'ref': 'heads/gh-pages'}), 200);
          }
          if (method == 'GET' && path == '/repos/sara/portfolio/pages/builds/latest') {
            return http.Response(jsonEncode({'status': 'built', 'commit': branchHeadSha}), 200);
          }
          if (method == 'HEAD' && req.url.host == 'sara.github.io') {
            expect(req.headers['authorization'], isNull);
            return http.Response('', publicStatus);
          }
          if (method == 'GET' && path == '/repos/sara/portfolio/pages') {
            if (!pagesEnabled) {
              return http.Response(jsonEncode({'message': 'Not Found'}), 404);
            }
            return http.Response(
              jsonEncode({
                'html_url': 'https://sara.github.io/portfolio/',
                'source': {'branch': 'gh-pages', 'path': '/'},
              }),
              200,
            );
          }
          if (method == 'POST' && path == '/repos/sara/portfolio/pages') {
            pagesEnabled = true;
            return http.Response(
              jsonEncode({'html_url': 'https://sara.github.io/portfolio/'}),
              201,
            );
          }
          return http.Response('Unexpected ${req.method} $path', 500);
        });

        final publisher = GitHubPagesPublisher(
          httpClient: mockHttp,
          secretStore: _InMemorySecretStore(),
        );
        await publisher.connect(token: 'ghp_test_token', repoName: 'portfolio');

        // 1st publish
        final siteV1 = {
          'index.html': Uint8List.fromList(utf8.encode('<a href="/about/">v1</a>')),
          'assets/style.css': Uint8List.fromList(utf8.encode('body{color:#111}')),
          'legacy.html': Uint8List.fromList(utf8.encode('<p>legacy</p>')),
        };
        final r1 = await publisher.publish(
          rawFiles: siteV1,
          derivedRepoSlug: 'portfolio',
        );
        expect(r1.url, 'https://sara.github.io/portfolio/');
        expect(r1.verified, isTrue);
        expect(commitCount, 1);
        expect(currentTree.keys, containsAll(['index.html', 'assets/style.css', 'legacy.html', '.nojekyll']));

        // Verify subpath link rewriting was applied
        final deployedIndex = storedBlobs[currentTree['index.html']!]!;
        expect(deployedIndex, contains('href="/portfolio/about/"'));

        // 2nd publish: modify index.html, keep style.css unchanged, delete legacy.html
        uploadedBlobPaths.clear();
        final siteV2 = {
          'index.html': Uint8List.fromList(utf8.encode('<a href="/about/">v2</a>')),
          'assets/style.css': Uint8List.fromList(utf8.encode('body{color:#111}')),
        };
        final r2 = await publisher.publish(
          rawFiles: siteV2,
          derivedRepoSlug: 'portfolio',
        );
        expect(commitCount, 2);
        // Only the 1 modified file should create a new blob
        expect(uploadedBlobPaths, hasLength(1));
        expect(r2.uploadedFiles, 1);
        expect(r2.unchangedFiles, 2); // style.css + .nojekyll
        expect(r2.deletedFiles, 1);
        expect(currentTree.containsKey('legacy.html'), isFalse);

        // 3rd publish with identical files creates 0 commits
        uploadedBlobPaths.clear();
        publicStatus = 404;
        final r3 = await publisher.publish(
          rawFiles: siteV2,
          derivedRepoSlug: 'portfolio',
        );
        expect(commitCount, 2);
        expect(uploadedBlobPaths, isEmpty);
        expect(r3.uploadedFiles, 0);
        expect(r3.verified, isFalse);
      },
    );

    test(
      'resolves owner/repo inputs, persists oauth authMode, and selects/creates repos',
      () async {
        final r1 = GitHubPagesPublisher.resolveTargetOwnerAndRepo(
          'my-site',
          defaultOwner: 'sara',
          fallbackSlug: 'fallback',
        );
        expect(r1.owner, 'sara');
        expect(r1.repo, 'my-site');

        final r2 = GitHubPagesPublisher.resolveTargetOwnerAndRepo(
          'other-org/Site Repo',
          defaultOwner: 'sara',
          fallbackSlug: 'fallback',
        );
        expect(r2.owner, 'other-org');
        expect(r2.repo, 'site-repo');

        final r3 = GitHubPagesPublisher.resolveTargetOwnerAndRepo(
          'https://github.com/acme/portfolio.git',
          defaultOwner: 'sara',
          fallbackSlug: 'fallback',
        );
        expect(r3.owner, 'acme');
        expect(r3.repo, 'portfolio');

        String? createdPath;
        Map<String, dynamic>? createdBody;

        final mockHttp = MockClient((req) async {
          if (req.method == 'GET' && req.url.path == '/user') {
            return http.Response(jsonEncode({'login': 'sara'}), 200);
          }
          if (req.method == 'GET' && req.url.path == '/user/repos') {
            return http.Response(
              jsonEncode([
                {
                  'full_name': 'sara/existing-site',
                  'name': 'existing-site',
                  'owner': {'login': 'sara'},
                  'private': true,
                  'default_branch': 'main',
                },
              ]),
              200,
            );
          }
          if (req.method == 'POST' && req.url.path == '/user/repos') {
            createdPath = req.url.path;
            createdBody = jsonDecode(req.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'full_name': 'sara/new-site',
                'name': 'new-site',
                'owner': {'login': 'sara'},
                'private': true,
                'default_branch': 'main',
              }),
              201,
            );
          }
          return http.Response('Unexpected ${req.method} ${req.url.path}', 500);
        });

        final publisher = GitHubPagesPublisher(
          httpClient: mockHttp,
          secretStore: _InMemorySecretStore(),
        );
        final status = await publisher.connect(
          token: 'gho_oauth_token',
          authMode: 'oauth',
        );
        expect(status.connected, isTrue);
        expect(status.authMode, 'oauth');
        expect(status.repositories, ['sara/existing-site']);

        final reloaded = await publisher.loadStatus();
        expect(reloaded.authMode, 'oauth');

        final selected = await publisher.selectRepository('other-org/custom-repo');
        expect(selected.repoName, 'other-org/custom-repo');

        final created = await publisher.createRepository(
          repoName: 'new-site',
          isPrivate: true,
        );
        expect(createdPath, '/user/repos');
        expect(createdBody?['private'], isTrue);
        expect(created.fullName, 'sara/new-site');
        expect((await publisher.loadStatus()).repoName, 'sara/new-site');
      },
    );
  });

  group('ArvanCloudPublisher & AwsSigV4Signer', () {
    test('AwsSigV4Signer generates canonical Authorization and SHA-256 headers', () {
      final headers = AwsSigV4Signer.signHeaders(
        method: 'GET',
        host: 's3.ir-thr-at1.arvanstorage.ir',
        path: '/my-bucket',
        query: const {'list-type': '2'},
        payloadBytes: Uint8List(0),
        accessKey: 'AKIAEXAMPLE',
        secretKey: 'SECRETEXAMPLE',
        region: 'ir-thr-at1',
        now: DateTime.utc(2026, 5, 1, 12, 0, 0),
      );

      expect(headers['x-amz-date'], '20260501T120000Z');
      expect(
        headers['x-amz-content-sha256'],
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
      expect(
        headers['Authorization'],
        startsWith(
          'AWS4-HMAC-SHA256 Credential=AKIAEXAMPLE/20260501/ir-thr-at1/s3/aws4_request, SignedHeaders=host;x-amz-content-sha256;x-amz-date, Signature=',
        ),
      );
    });

    test('creates bucket, configures website, and syncs incrementally', () async {
      var bucketCreated = false;
      var websiteConfigured = false;
      final objects = <String, Uint8List>{};
      final putKeys = <String>[];
      final deletedKeys = <String>[];

      final mockHttp = MockClient((req) async {
        final method = req.method;
        final path = req.url.path;

        if (method == 'GET' && path == '/' && req.url.query.isEmpty) {
          return http.Response('<ListAllMyBucketsResult/>', 200);
        }
        if (method == 'HEAD' && path == '/sara-site') {
          return http.Response('', bucketCreated ? 200 : 404);
        }
        if (method == 'PUT' &&
            path == '/sara-site' &&
            req.url.queryParameters.containsKey('website')) {
          websiteConfigured = true;
          return http.Response('', 200);
        }
        if (method == 'PUT' && path == '/sara-site') {
          bucketCreated = true;
          return http.Response('', 200);
        }
        if (method == 'GET' &&
            path == '/sara-site' &&
            req.url.queryParameters['list-type'] == '2') {
          final buf = StringBuffer(
            '<ListBucketResult><IsTruncated>false</IsTruncated>',
          );
          for (final entry in objects.entries) {
            final etag = md5.convert(entry.value).toString();
            buf.write(
              '<Contents><Key>${entry.key}</Key><ETag>"$etag"</ETag></Contents>',
            );
          }
          buf.write('</ListBucketResult>');
          return http.Response(buf.toString(), 200);
        }
        if (method == 'GET' && path.startsWith('/sara-site/')) {
          final key = path.substring('/sara-site/'.length);
          final data = objects[key];
          if (data == null) return http.Response('', 404);
          return http.Response.bytes(data, 200);
        }
        if (method == 'PUT' && path.startsWith('/sara-site/')) {
          final key = path.substring('/sara-site/'.length);
          objects[key] = req.bodyBytes;
          if (key != asanManifestFilename) putKeys.add(key);
          return http.Response('', 200);
        }
        if (method == 'DELETE' && path.startsWith('/sara-site/')) {
          final key = path.substring('/sara-site/'.length);
          objects.remove(key);
          deletedKeys.add(key);
          return http.Response('', 204);
        }
        return http.Response('Unexpected $method ${req.url}', 500);
      });

      final publisher = ArvanCloudPublisher(
        httpClient: mockHttp,
        secretStore: _InMemorySecretStore(),
        useWebRelay: false,
      );
      await publisher.connect(
        accessKey: 'arvan-ak',
        secretKey: 'arvan-sk',
        bucketName: 'sara-site',
      );

      final v1 = {
        'index.html': Uint8List.fromList(utf8.encode('<h1>V1</h1>')),
        'css/app.css': Uint8List.fromList(utf8.encode('body{margin:0}')),
        'stale.html': Uint8List.fromList(utf8.encode('<p>stale</p>')),
      };
      final r1 = await publisher.publish(
        rawFiles: v1,
        derivedBucketSlug: 'sara-site',
      );
      expect(bucketCreated, isTrue);
      expect(websiteConfigured, isTrue);
      expect(r1.url, 'https://sara-site.s3-website.ir-thr-at1.arvanstorage.ir/');
      expect(putKeys, unorderedEquals(['index.html', 'css/app.css', 'stale.html']));

      putKeys.clear();
      deletedKeys.clear();

      final v2 = {
        'index.html': Uint8List.fromList(utf8.encode('<h1>V2</h1>')),
        'css/app.css': Uint8List.fromList(utf8.encode('body{margin:0}')),
      };
      final r2 = await publisher.publish(
        rawFiles: v2,
        derivedBucketSlug: 'sara-site',
      );
      expect(putKeys, ['index.html']);
      expect(deletedKeys, ['stale.html']);
      expect(r2.uploadedFiles, 1);
      expect(r2.unchangedFiles, 1);
      expect(r2.deletedFiles, 1);
    });
  });

  group('FtpPublisher & NativeSocketFtpTransport', () {
    test('publishes deltas cleanly and skips unchanged subsequent syncs', () async {
      final transport = _FakeFtpTransport();
      final publisher = FtpPublisher(
        transport: transport,
        secretStore: _InMemorySecretStore(),
      );

      await publisher.saveAndTestConnection(
        const FtpCredentials(
          host: 'ftp.example.com',
          port: 21,
          username: 'user',
          password: 'secret',
          remotePath: '/public_html',
          publicUrl: 'https://example.com/',
        ),
      );

      final v1 = {
        'index.html': Uint8List.fromList(utf8.encode('<h1>FTP V1</h1>')),
        'about.html': Uint8List.fromList(utf8.encode('<p>Keep me</p>')),
        'old.html': Uint8List.fromList(utf8.encode('<p>Delete me</p>')),
      };
      final r1 = await publisher.publish(rawFiles: v1);
      expect(r1.url, 'https://example.com/');
      expect(r1.uploadedFiles, 3);
      expect(transport.syncCalls, 1);

      transport.uploadedPaths.clear();
      transport.deletedPaths.clear();

      final v2 = {
        'index.html': Uint8List.fromList(utf8.encode('<h1>FTP V2</h1>')),
        'about.html': Uint8List.fromList(utf8.encode('<p>Keep me</p>')),
      };
      final r2 = await publisher.publish(rawFiles: v2);
      expect(r2.uploadedFiles, 1);
      expect(r2.unchangedFiles, 1);
      expect(r2.deletedFiles, 1);
      expect(transport.uploadedPaths, ['index.html']);
      expect(transport.deletedPaths, ['old.html']);
      expect(transport.syncCalls, 2);

      final r3 = await publisher.publish(rawFiles: v2);
      expect(r3.uploadedFiles, 0);
      expect(r3.deletedFiles, 0);
      expect(transport.syncCalls, 2);
    });

    test('NativeSocketFtpTransport speaks passive FTP over loopback TCP socket', () async {
      final stored = <String, Uint8List>{};
      final controlServer = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(controlServer.close);

      controlServer.listen((client) async {
        client.write('220 Mock FTP Ready\r\n');
        Socket? pendingDataListenerSocket;
        ServerSocket? dataServer;

        await for (final line in utf8.decoder.bind(client).transform(const LineSplitter())) {
          final upper = line.toUpperCase();
          if (upper.startsWith('USER ')) {
            client.write('331 Password required\r\n');
          } else if (upper.startsWith('PASS ')) {
            client.write('230 Logged in\r\n');
          } else if (upper == 'TYPE I') {
            client.write('200 Switching to Binary mode\r\n');
          } else if (upper == 'EPSV') {
            await dataServer?.close();
            final bound = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
            dataServer = bound;
            final port = bound.port;
            final accepted = bound.first.then((s) => pendingDataListenerSocket = s);
            client.write('229 Entering Extended Passive Mode (|||$port|)\r\n');
            await accepted.timeout(const Duration(seconds: 5), onTimeout: () => throw TimeoutException('data'));
          } else if (upper.startsWith('MKD ')) {
            client.write('257 Directory created\r\n');
          } else if (upper.startsWith('RETR ')) {
            final path = line.substring(5).trim();
            final data = stored[path];
            if (data == null) {
              await pendingDataListenerSocket?.close();
              pendingDataListenerSocket = null;
              client.write('550 File not found\r\n');
            } else {
              client.write('150 Opening data connection\r\n');
              pendingDataListenerSocket!.add(data);
              await pendingDataListenerSocket!.close();
              pendingDataListenerSocket = null;
              client.write('226 Transfer complete\r\n');
            }
          } else if (upper.startsWith('STOR ')) {
            final path = line.substring(5).trim();
            client.write('150 Ok to send data\r\n');
            final builder = BytesBuilder(copy: false);
            await for (final chunk in pendingDataListenerSocket!) {
              builder.add(chunk);
            }
            stored[path] = builder.takeBytes();
            pendingDataListenerSocket = null;
            client.write('226 Transfer complete\r\n');
          } else if (upper.startsWith('DELE ')) {
            final path = line.substring(5).trim();
            stored.remove(path);
            client.write('250 Deleted\r\n');
          } else if (upper == 'QUIT') {
            client.write('221 Goodbye\r\n');
            await dataServer?.close();
            await client.close();
            break;
          } else {
            client.write('502 Not implemented\r\n');
          }
        }
      });

      final publisher = FtpPublisher(
        transport: NativeSocketFtpTransport(),
        secretStore: _InMemorySecretStore(),
      );
      await publisher.saveAndTestConnection(
        FtpCredentials(
          host: InternetAddress.loopbackIPv4.address,
          port: controlServer.port,
          username: 'sara',
          password: 'pw',
          remotePath: '/www',
        ),
      );

      final result = await publisher.publish(
        rawFiles: {
          'index.html': Uint8List.fromList(utf8.encode('<h1>Loopback</h1>')),
        },
      );
      expect(result.uploadedFiles, 1);
      expect(utf8.decode(stored['/www/index.html']!), '<h1>Loopback</h1>');
      expect(stored.containsKey('/www/$asanManifestFilename'), isTrue);
    });
  });
}
