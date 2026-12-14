import 'dart:js_interop';

@JS('asanEvictCachedSample')
external JSPromise<JSAny?> _evict(String url);

Future<void> evictCachedSample(String url) async {
  await _evict(url).toDart;
}
