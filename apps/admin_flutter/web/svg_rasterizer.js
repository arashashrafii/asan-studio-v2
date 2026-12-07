(function () {
  function rasterizeSvg(svgText, width, height) {
    const w = width || 800;
    const h = height || 600;
    return new Promise((resolve, reject) => {
      try {
        const blob = new Blob([svgText], { type: 'image/svg+xml;charset=utf-8' });
        const url = URL.createObjectURL(blob);
        const img = new Image();
        img.onload = () => {
          try {
            const canvas = document.createElement('canvas');
            canvas.width = w;
            canvas.height = h;
            const ctx = canvas.getContext('2d');
            ctx.fillStyle = '#ffffff';
            ctx.fillRect(0, 0, w, h);
            ctx.drawImage(img, 0, 0, w, h);
            URL.revokeObjectURL(url);
            canvas.toBlob(
              (pngBlob) => {
                if (!pngBlob) {
                  reject(new Error('Canvas failed to encode PNG'));
                  return;
                }
                pngBlob.arrayBuffer().then((buf) => {
                  resolve(new Uint8Array(buf));
                }, reject);
              },
              'image/png',
              0.92,
            );
          } catch (err) {
            URL.revokeObjectURL(url);
            reject(err);
          }
        };
        img.onerror = () => {
          URL.revokeObjectURL(url);
          reject(new Error('Failed to decode SVG artwork'));
        };
        img.src = url;
      } catch (err) {
        reject(err);
      }
    });
  }

  globalThis.asanRasterizeSvg = rasterizeSvg;
})();
