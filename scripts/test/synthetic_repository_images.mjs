import {deflateSync} from 'node:zlib';
// Synthetic deterministic PNGs only. No source material from private sites.
function crc32(bytes) {
  let crc = 0xffffffff;
  for (const b of bytes) { crc ^= b; for (let bit=0;bit<8;bit++) crc = (crc >>> 1) ^ ((crc & 1) ? 0xedb88320 : 0); }
  return (crc ^ 0xffffffff) >>> 0;
}
function pngChunk(type, data) {
  const name = Buffer.from(type); const out = Buffer.alloc(12 + data.length);
  out.writeUInt32BE(data.length, 0); name.copy(out, 4); data.copy(out, 8);
  out.writeUInt32BE(crc32(Buffer.concat([name, data])), 8 + data.length); return out;
}
export function png(index) {
  const w=96,h=96,raw=Buffer.alloc(h*(w*3+1));
  let seed=(index+1)*1234567;
  for(let row=0;row<h;row++) for(let col=1;col<=w*3;col++) {
    seed=(Math.imul(seed,1664525)+1013904223)>>>0; raw[row*(w*3+1)+col]=seed>>>24;
  }
  const header=Buffer.alloc(13);header.writeUInt32BE(w);header.writeUInt32BE(h,4);header[8]=8;header[9]=2;
  return Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),pngChunk('IHDR',header),pngChunk('IDAT',deflateSync(raw)),pngChunk('IEND',Buffer.alloc(0))]);
}

// Small deterministic flat-color synthetic images; never sourced from a user.
export const jpeg=Buffer.from('/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/2wBDAQkJCQwLDBgNDRgyIRwhMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjL/wAARCAAwAEADASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwBlFFFeafBhRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAf/2Q==','base64');
export const webp=Buffer.from('UklGRkoAAABXRUJQVlA4ID4AAACQAwCdASpAADAAPm02mEkkIyKhIqgAgA2JZwB2AAAqNMY4fBmAAP6uF/+IXextv//1OP/k4/+Tj+soAAAAAA==','base64');
export const animatedPng=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAEAAAAAwCAIAAAAuKetIAAAACGFjVEwAAAACAAAAAPONk3AAAAAaZmNUTAAAAAAAAABAAAAAMAAAAAAAAAAAAAEACgAAtckmmQAAAFVJREFUeJztz0ENwCAAwEBAAyLwLwodE8HjsqSnoJ337PFnSwe8akBrQGtAa0BrQGtAa0BrQGtAa0BrQGtAa0BrQGtAa0BrQGtAa0BrQGtAa0BrQPsA7N8Bgh4U+1MAAAAaZmNUTAAAAAEAAABAAAAAMAAAAAAAAAAAAAEACgAALrrMTQAAAFhmZEFUAAAAAnic7c9BDcAgAMBAQAPC8B/ETASPy5Kegnbuc8efLR3wqgGtAa0BrQGtAa0BrQGtAa0BrQGtAa0BrQGtAa0BrQGtAa0BrQGtAa0BrQGtAe0DKPQBoKmTto8AAAAASUVORK5CYII=','base64');
export const animatedWebp=Buffer.from('UklGRogAAABXRUJQVlA4WAoAAAACAAAAPwAALwAAQU5JTQYAAAAAAAAAAABBTk1GKgAAAAAAAAAAAD8AAC8AAGQAAAJWUDhMEQAAAC8/wAsAB1CUmpei/4GI6H8AAEFOTUYqAAAAAAAAAAAAPwAALwAAZAAAAFZQOEwRAAAALz/ACwAHUKhSlLv/gYjofwAA','base64');

export function largePng() {
  const original=png(0);
  return Buffer.concat([original.subarray(0,-12),pngChunk('raNd',Buffer.alloc(16*1024*1024)),original.subarray(-12)]);
}
export function oversizedPixelPng() {
  const original=png(0);
  const header=Buffer.from(original.subarray(16,29));
  header.writeUInt32BE(8192,0);header.writeUInt32BE(8192,4);
  return Buffer.concat([original.subarray(0,8),pngChunk('IHDR',header),original.subarray(33)]);
}
