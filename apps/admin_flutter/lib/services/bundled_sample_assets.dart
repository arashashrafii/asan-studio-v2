export 'bundled_sample_assets_native.dart'
    if (dart.library.js_interop) 'bundled_sample_assets_web.dart'
    show prepareBundledSampleAssets, loadBundledSampleAsset, loadBundledTheme,
        clearProjectWebCacheEntries;
