(() => {
  const worker = new Worker(new URL('worker.js', document.currentScript.src));
  const pending = new Map();
  let nextId = 0;
  let ready;
  let failed;
  let cachedThemesJson = '[]';
  const startup = new Promise((resolve, reject) => {
    ready = resolve;
    failed = reject;
  });
  // Report initialization errors when a build is requested.
  startup.catch(() => {});
  worker.onmessage = ({ data }) => {
    if (data.ready) {
      if (typeof data.themesJson === 'string') {
        cachedThemesJson = data.themesJson;
      }
      ready(cachedThemesJson);
    }
    if (data.startupError) failed(new Error(data.startupError));
    const task = pending.get(data.id);
    if (!task) return;
    pending.delete(data.id);
    if (data.error) task.reject(new Error(data.error));
    else if (typeof data.themesJson === 'string') task.resolve(data.themesJson);
    else task.resolve(data.files);
  };
  worker.onerror = (event) => {
    const error = new Error(event.message || 'Hugo worker stopped');
    failed(error);
    for (const task of pending.values()) task.reject(error);
    pending.clear();
    worker.terminate();
    globalThis.asanHugoBuild = async () => { throw error; };
    globalThis.asanHugoThemes = async () => { throw error; };
  };
  // The canonical sample's media can be read after the network is disabled.
  const sampleCache = 'asan-hugo-sample-v1';
  const base = document.baseURI;
  const assetUrl = (asset) => new URL('assets/' + asset, base).href;
  globalThis.asanCacheSampleAssets = (assets) => {
    const task = (async () => {
      const cache = await caches.open(sampleCache);
      const urls = assets.map(assetUrl);
      const missing = (await Promise.all(urls.map(async (url) =>
        (await cache.match(url)) ? null : url))).filter(Boolean);
      if (missing.length) await cache.addAll(missing);
    })();
    globalThis.asanHugoAssetsReady = task;
    return task;
  };
  globalThis.asanEvictCachedSample = async (url) => {
    if (!globalThis.caches) return false;
    const names = await caches.keys();
    if (!names.includes(sampleCache)) return false;
    const cache = await caches.open(sampleCache);
    return cache.delete(url);
  };
  globalThis.asanClearProjectCacheEntries = (assets) => {
    const task = (async () => {
      if (!globalThis.caches) return null;
      const cacheNames = await caches.keys();
      if (!cacheNames.includes(sampleCache)) return 0;
      const cache = await caches.open(sampleCache);
      const bundledUrls = new Set(assets.map(assetUrl));
      const keys = await cache.keys();
      let removed = 0;
      for (const request of keys) {
        if (bundledUrls.has(request.url)) continue;
        if (await cache.delete(request)) removed++;
      }
      return removed;
    })();
    return task;
  };
  globalThis.asanReadSampleAsset = async (asset) => {
    const cache = await caches.open(sampleCache);
    const response = await cache.match(assetUrl(asset));
    return response ? new Uint8Array(await response.arrayBuffer()) : null;
  };

  globalThis.asanHugoReady = startup;
  globalThis.asanHugoThemes = async () => {
    await startup;
    return cachedThemesJson;
  };
  globalThis.asanHugoBuild = async (content, media, themeId = '', themeBundle = new Uint8Array()) => {
    await startup;
    return new Promise((resolve, reject) => {
      const id = nextId++;
      pending.set(id, { resolve, reject });
      try {
        const bundle = themeBundle.slice();
        worker.postMessage({ id, content, media, themeId, themeBundle: bundle }, [bundle.buffer]);
      } catch (error) {
        pending.delete(id);
        reject(error);
      }
    });
  };
})();
