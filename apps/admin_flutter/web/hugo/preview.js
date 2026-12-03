(() => {
  const virtualOrigin = 'https://asan-preview.invalid';
  const decoder = new TextDecoder();
  const types = {
    avif: 'image/avif', css: 'text/css', gif: 'image/gif', ico: 'image/x-icon',
    jpeg: 'image/jpeg', jpg: 'image/jpeg', png: 'image/png', svg: 'image/svg+xml',
    webp: 'image/webp', woff: 'font/woff', woff2: 'font/woff2',
  };

  globalThis.asanMountHugoPreview = (iframe, entries) => {
    const files = new Map(entries);
    const objectUrls = new Map();
    let route;
    let fragment;

    function resolve(value, base) {
      try {
        return new URL(value, base);
      } catch {
        return null;
      }
    }

    function filePath(url) {
      if (url?.origin !== virtualOrigin) return null;
      try {
        return decodeURIComponent(url.pathname.slice(1));
      } catch {
        return null;
      }
    }

    function assetUrl(value, base) {
      if (value.startsWith('data:')) return value;
      const path = filePath(resolve(value, base));
      if (!files.has(path)) return null;
      if (!objectUrls.has(path)) {
        const type = types[path.split('.').pop().toLowerCase()];
        objectUrls.set(path, URL.createObjectURL(new Blob([files.get(path)], { type })));
      }
      return objectUrls.get(path);
    }

    function render(url) {
      const path = filePath(url);
      if (path === null) return;
      const page = path.endsWith('.html')
        ? path
        : path.replace(/\/?$/, '/') + 'index.html';
      const bytes = files.get(page === '/index.html' ? 'index.html' : page);
      if (!bytes) return;

      route = url;
      fragment = url.hash;
      const doc = new DOMParser().parseFromString(decoder.decode(bytes), 'text/html');
      for (const element of doc.querySelectorAll('base, meta[http-equiv], link:not([rel="stylesheet"]):not([rel="icon"])')) {
        element.remove();
      }
      for (const element of doc.querySelectorAll('img[src], link[href]')) {
        const attribute = element.localName === 'img' ? 'src' : 'href';
        const local = assetUrl(element.getAttribute(attribute), route);
        if (local) element.setAttribute(attribute, local);
        else element.removeAttribute(attribute);
      }
      for (const element of doc.querySelectorAll('[srcset]')) {
        element.removeAttribute('srcset');
      }

      const policy = doc.createElement('meta');
      policy.httpEquiv = 'Content-Security-Policy';
      policy.content = "default-src 'none'; script-src 'none'; img-src blob: data:; style-src 'unsafe-inline' blob:; font-src blob: data:; form-action 'none'; base-uri 'none'";
      doc.head.prepend(policy);
      iframe.srcdoc = '<!doctype html>' + doc.documentElement.outerHTML;
    }

    function scrollToFragment(doc) {
      if (!fragment) return;
      try {
        doc.getElementById(decodeURIComponent(fragment.slice(1)))?.scrollIntoView();
      } catch {
        // Ignore invalid percent-encoding in fragment links.
      }
    }

    function onLoad() {
      const doc = iframe.contentDocument;
      if (!doc) return;
      scrollToFragment(doc);
      doc.addEventListener('click', (event) => {
        const link = event.target.closest?.('a[href]');
        if (!link) return;
        event.preventDefault();
        const value = link.getAttribute('href');
        const url = resolve(value, route);
        if (value.startsWith('#')) {
          fragment = url?.hash;
          scrollToFragment(doc);
        } else {
          render(url);
        }
      });
    }

    // Same origin lets the parent handle navigation. The sandbox blocks
    // scripts and forms in the generated content.
    iframe.setAttribute('sandbox', 'allow-same-origin');
    iframe.addEventListener('load', onLoad);
    render(new URL('/', virtualOrigin));
    return () => {
      iframe.removeEventListener('load', onLoad);
      for (const url of objectUrls.values()) URL.revokeObjectURL(url);
    };
  };
})();
