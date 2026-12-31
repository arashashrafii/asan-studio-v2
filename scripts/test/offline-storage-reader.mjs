// Read-only verification of committed state in the real Flutter Web app.
export function readOfflineString(page, key) {
  return page.evaluate(async (key) => {
    const name = 'asan-studio-offline-data-v1';
    if (!(await indexedDB.databases()).some(db => db.name === name)) return null;
    const db = await new Promise((resolve, reject) => {
      const r = indexedDB.open(name, 1);
      r.onsuccess = () => resolve(r.result);
      r.onerror = () => reject(r.error);
    });
    try {
      const get = key => new Promise((resolve, reject) => {
        const request = db.transaction('strings', 'readonly').objectStore('strings').get(key);
        request.onsuccess = () => resolve(request.result);
        request.onerror = () => reject(request.error);
      });
      const prefix = `${encodeURIComponent(key)}/`;
      const manifest = await get(`${prefix}manifest`);
      if (!manifest || manifest.split('|').at(-1) === 'deleted') return null;
      const [count, length] = manifest.split('|').at(-1).split(':').map(Number);
      const chunks = [];
      for (let i = 0; i < count; i++) chunks.push(await get(`${prefix}${i}`));
      const result = chunks.join('');
      if (result.length !== length) throw new Error('Incomplete offline value');
      return result;
    } finally { db.close(); }
  }, key);
}
export async function readOfflineContent(page) {
  const raw = await readOfflineString(page, 'studio-offline-content-v2');
  return raw == null ? null : JSON.parse(raw);
}
