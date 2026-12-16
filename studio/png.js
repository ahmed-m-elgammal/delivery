// A 24-bit PNG writer. Both stores want screenshots with no alpha channel
// (Apple: "Images can't include alpha channels"; Google: "24-bit PNG (no
// alpha)"), and a canvas only produces RGBA. This takes the canvas pixels and
// writes colour-type-2 PNG bytes instead, using the browser's own deflate.
(function () {
  const CRC = (() => {
    const t = new Uint32Array(256);
    for (let n = 0; n < 256; n++) {
      let c = n;
      for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
      t[n] = c >>> 0;
    }
    return t;
  })();

  function crc32(bytes) {
    let c = 0xffffffff;
    for (let i = 0; i < bytes.length; i++) c = CRC[(c ^ bytes[i]) & 0xff] ^ (c >>> 8);
    return (c ^ 0xffffffff) >>> 0;
  }

  function chunk(type, data) {
    const out = new Uint8Array(12 + data.length);
    const dv = new DataView(out.buffer);
    dv.setUint32(0, data.length);
    for (let i = 0; i < 4; i++) out[4 + i] = type.charCodeAt(i);
    out.set(data, 8);
    const body = out.subarray(4, 8 + data.length);
    dv.setUint32(8 + data.length, crc32(body));
    return out;
  }

  async function deflate(bytes) {
    const cs = new CompressionStream('deflate');
    const w = cs.writable.getWriter();
    w.write(bytes);
    w.close();
    const parts = [];
    const reader = cs.readable.getReader();
    for (;;) {
      const { value, done } = await reader.read();
      if (done) break;
      parts.push(value);
    }
    const total = parts.reduce((n, p) => n + p.length, 0);
    const out = new Uint8Array(total);
    let o = 0;
    for (const p of parts) {
      out.set(p, o);
      o += p.length;
    }
    return out;
  }

  async function encodePNG24(imageData) {
    const { width: w, height: h, data } = imageData;
    const stride = w * 3 + 1;
    const raw = new Uint8Array(stride * h);
    for (let y = 0; y < h; y++) {
      const o = y * stride;
      raw[o] = 0; // filter: none
      for (let x = 0; x < w; x++) {
        const i = (y * w + x) * 4;
        const j = o + 1 + x * 3;
        raw[j] = data[i];
        raw[j + 1] = data[i + 1];
        raw[j + 2] = data[i + 2];
      }
    }
    const ihdr = new Uint8Array(13);
    const dv = new DataView(ihdr.buffer);
    dv.setUint32(0, w);
    dv.setUint32(4, h);
    ihdr[8] = 8; // bit depth
    ihdr[9] = 2; // colour type: truecolour, no alpha
    ihdr[10] = 0;
    ihdr[11] = 0;
    ihdr[12] = 0;
    const parts = [
      new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
      chunk('IHDR', ihdr),
      chunk('IDAT', await deflate(raw)),
      chunk('IEND', new Uint8Array(0)),
    ];
    const total = parts.reduce((n, p) => n + p.length, 0);
    const out = new Uint8Array(total);
    let o = 0;
    for (const p of parts) {
      out.set(p, o);
      o += p.length;
    }
    return out;
  }

  window.encodePNG24 = encodePNG24;
})();
