// The studio: the set as data, edited on the page, exported at any preset.
// compose.js draws, png.js writes the bytes, this file holds the state and the
// screen around them.
(function () {
  const theme = window.STUDIO_THEME;
  const shots = window.STUDIO_SHOTS;
  const screens = window.STUDIO_SCREENS;

  // The one rule that rejects a listing: no pricing words in the frame
  // (Guideline 2.3.7). A later edit is the way one comes back.
  const BANNED = ['free', 'discount', 'offer', 'deal', 'save', '%', 'مجان', 'خصم', 'عرض', 'تخفيض', 'أرخص'];

  // #ar opens straight into the Arabic set; #ar/ipad also picks the preset
  const hash = (location.hash || '').replace('#', '').split('/');
  let lang = hash[0] === 'ar' ? 'ar' : 'en';
  const hashPreset = hash[1] && theme.presets.some((p) => p.id === hash[1]) ? hash[1] : null;
  let presetId = hashPreset || theme.presets[0].id;

  const $ = (id) => document.getElementById(id);
  const preset = () => theme.presets.find((p) => p.id === presetId);

  function flagged(text) {
    const t = String(text || '').toLowerCase();
    return BANNED.filter((w) => t.includes(w.toLowerCase()));
  }

  function fileName(shot, p, lg) {
    if (!p.screenSet) return `feature-graphic-${lg}.png`;
    return `shot-${shot.id}-${lg}-${p.id}.png`;
  }

  function svgURL(shot, p, lg) {
    const svg = window.composeSVG(shot, theme, p, lg, screens);
    const blob = new Blob([svg], { type: 'image/svg+xml' });
    return URL.createObjectURL(blob);
  }

  function toBase64(bytes) {
    let s = '';
    const CH = 0x8000;
    for (let i = 0; i < bytes.length; i += CH) {
      s += String.fromCharCode.apply(null, bytes.subarray(i, i + CH));
    }
    return btoa(s);
  }

  async function rasterise(shot, p, lg) {
    const svg = window.composeSVG(shot, theme, p, lg, screens);
    const url = URL.createObjectURL(new Blob([svg], { type: 'image/svg+xml' }));
    const img = new Image();
    img.src = url;
    await img.decode();
    const c = document.createElement('canvas');
    c.width = p.w;
    c.height = p.h;
    const ctx = c.getContext('2d', { alpha: false });
    ctx.fillStyle = '#ffffff';
    ctx.fillRect(0, 0, p.w, p.h);
    ctx.drawImage(img, 0, 0, p.w, p.h);
    URL.revokeObjectURL(url);
    const data = ctx.getImageData(0, 0, p.w, p.h);
    return window.encodePNG24(data);
  }

  async function exportOne(shot, p, lg) {
    const bytes = await rasterise(shot, p, lg);
    return { name: fileName(shot, p, lg), base64: toBase64(bytes) };
  }

  async function exportPreset(p, lg) {
    if (!p.screenSet) {
      const feature = { id: 'feature', en: theme.feature.en, ar: theme.feature.ar };
      return [await exportOne(feature, p, lg)];
    }
    const out = [];
    for (const shot of shotsFor(p)) {
      out.push(await exportOne(shot, p, lg));
    }
    return out;
  }

  const ordered = () => shots.slice().sort((a, b) => a.order - b.order);

  // A shot can sit outside a preset. The iPad checkout cannot keep the promo
  // field out of frame (docs/app-store/screenshots.md), so it is not part of
  // that set, and neither the editor nor an export may bring it back.
  const omitted = (s, p) => Boolean(p) && Array.isArray(s.omit) && s.omit.includes(p.id);
  const shotsFor = (p) => ordered().filter((s) => !omitted(s, p));

  function download(name, bytes, mime) {
    const blob = new Blob([bytes], { type: mime || 'image/png' });
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = name;
    a.click();
    setTimeout(() => URL.revokeObjectURL(a.href), 4000);
  }

  function status(msg) {
    $('status').textContent = msg;
  }

  function renderBanner() {
    const bad = [];
    for (const s of [...ordered(), { id: 'feature', en: theme.feature.en, ar: theme.feature.ar }]) {
      const f = [...flagged(s.en), ...flagged(s.ar)];
      if (f.length) bad.push(`${s.id}: ${[...new Set(f)].join(', ')}`);
    }
    const b = $('banner');
    if (bad.length) {
      b.className = 'banner show';
      b.textContent = 'Pricing word in a caption (Guideline 2.3.7 will reject the listing): ' + bad.join(' | ');
    } else {
      b.className = 'banner';
      b.textContent = '';
    }
  }

  function renderGrid() {
    const grid = $('grid');
    grid.innerHTML = '';
    const p = preset();
    const list = p.screenSet
      ? shotsFor(p)
      : [{ id: 'feature', order: 0, en: theme.feature.en, ar: theme.feature.ar }];
    for (const s of list) {
      const card = document.createElement('div');
      card.className = 'card' + (flagged(s.en).length || flagged(s.ar).length ? ' flagged' : '');

      const img = document.createElement('img');
      img.className = 'shot';
      img.loading = 'lazy';
      img.src = svgURL(s, p, lang);
      card.appendChild(img);

      const body = document.createElement('div');
      body.className = 'body';

      const row = document.createElement('div');
      row.className = 'row';
      row.innerHTML = `<span class="idx">${String(s.order).padStart(2, '0')}</span><span class="name">${s.id}</span>`;
      const ord = document.createElement('input');
      ord.type = 'number';
      ord.className = 'order';
      ord.value = s.order;
      ord.title = 'order';
      ord.onchange = () => {
        s.order = Number(ord.value) || s.order;
        renderGrid();
      };
      if (!p.screenSet) ord.style.display = 'none';
      row.appendChild(ord);
      body.appendChild(row);

      for (const lg of ['en', 'ar']) {
        const ta = document.createElement('textarea');
        ta.value = s[lg];
        ta.dir = lg === 'ar' ? 'rtl' : 'ltr';
        ta.oninput = () => {
          if (p.screenSet) s[lg] = ta.value;
          else theme.feature[lg] = ta.value;
          renderBanner();
        };
        body.appendChild(ta);
      }
      card.appendChild(body);
      grid.appendChild(card);
    }
  }

  function renderControls() {
    const sel = $('preset');
    sel.innerHTML = '';
    for (const p of theme.presets) {
      const o = document.createElement('option');
      o.value = p.id;
      o.textContent = `${p.label} — ${p.w}x${p.h}`;
      if (p.id === presetId) o.selected = true;
      sel.appendChild(o);
    }
    const list = $('presets');
    list.innerHTML = '';
    for (const p of theme.presets) {
      const d = document.createElement('div');
      d.innerHTML = `<b>${p.id}</b><span>${p.w}x${p.h}${p.screenSet ? ' · ' + p.screenSet : ''}</span>`;
      list.appendChild(d);
    }
    const g = theme.geometry;
    const c = theme.colors;
    for (const k of ['fieldFrom', 'fieldMid', 'fieldTo', 'headline']) {
      $(`c-${k}`).value = c[k];
    }
    $('g-phoneScale').value = g.phoneScale;
    $('g-phoneTop').value = g.phoneTop;
    $('g-headlineSizeEn').value = g.headlineSizeEn;
    $('v-phoneScale').textContent = g.phoneScale.toFixed(2);
    $('v-phoneTop').textContent = g.phoneTop.toFixed(3);
    $('v-headlineSizeEn').textContent = g.headlineSizeEn.toFixed(3);
  }

  function wire() {
    $('preset').onchange = (e) => {
      presetId = e.target.value;
      renderGrid();
    };
    for (const b of $('langSeg').querySelectorAll('button')) {
      b.onclick = () => {
        lang = b.dataset.lang;
        for (const x of $('langSeg').querySelectorAll('button')) {
          x.setAttribute('aria-pressed', String(x.dataset.lang === lang));
        }
        renderGrid();
      };
    }
    for (const k of ['fieldFrom', 'fieldMid', 'fieldTo', 'headline']) {
      $(`c-${k}`).oninput = (e) => {
        theme.colors[k] = e.target.value;
        renderGrid();
      };
    }
    const bindRange = (id, path, digits) => {
      $(`g-${id}`).oninput = (e) => {
        theme.geometry[path] = Number(e.target.value);
        $(`v-${id}`).textContent = Number(e.target.value).toFixed(digits);
        renderGrid();
      };
    };
    bindRange('phoneScale', 'phoneScale', 2);
    bindRange('phoneTop', 'phoneTop', 3);
    bindRange('headlineSizeEn', 'headlineSizeEn', 3);

    $('addPreset').onclick = () => {
      const w = Number($('npW').value);
      const h = Number($('npH').value);
      const set = $('npSet').value;
      if (!w || !h) return status('A preset needs a width and a height.');
      const id = `${set}-${w}x${h}`;
      theme.presets.push({ id, label: `Custom ${w}x${h}`, w, h, screenSet: set, screenW: w, screenH: h });
      presetId = id;
      renderControls();
      renderGrid();
      status(`Added ${id}. It reuses the ${set} screens; render new screens if the device width changes.`);
    };

    $('exportOne').onclick = async () => {
      const p = preset();
      $('exportOne').disabled = true;
      status('Exporting…');
      try {
        const files = await exportPreset(p, lang);
        for (const f of files) {
          const bin = Uint8Array.from(atob(f.base64), (c) => c.charCodeAt(0));
          download(f.name, bin);
          await new Promise((r) => setTimeout(r, 120));
        }
        status(`Exported ${files.length} files at ${p.w}x${p.h}.`);
      } catch (e) {
        status('Export failed: ' + e.message);
      }
      $('exportOne').disabled = false;
    };

    $('exportAll').onclick = async () => {
      $('exportAll').disabled = true;
      let n = 0;
      try {
        for (const p of theme.presets) {
          for (const lg of ['en', 'ar']) {
            status(`Exporting ${p.id} ${lg}…`);
            const files = await exportPreset(p, lg);
            for (const f of files) {
              const bin = Uint8Array.from(atob(f.base64), (c) => c.charCodeAt(0));
              download(f.name, bin);
              await new Promise((r) => setTimeout(r, 120));
            }
            n += files.length;
          }
        }
        status(`Exported ${n} files. Your browser may ask to allow multiple downloads.`);
      } catch (e) {
        status('Export failed: ' + e.message);
      }
      $('exportAll').disabled = false;
    };

    $('saveShots').onclick = () => {
      const body =
        '// The set, as data: order, screen, and the caption in each language.\n' +
        'window.STUDIO_SHOTS = ' + JSON.stringify(ordered(), null, 2) + ';\n';
      download('shots.js', body, 'text/javascript');
    };
    $('saveTheme').onclick = () => {
      const body = 'window.STUDIO_THEME = ' + JSON.stringify(theme, null, 2) + ';\n';
      download('theme.js', body, 'text/javascript');
    };
  }

  // The headless exporter drives the same path the buttons do.
  window.studioAPI = {
    theme,
    shots,
    presetId: () => presetId,
    exportPreset: async (id, lg) => exportPreset(theme.presets.find((p) => p.id === id), lg),
    exportShot: async (id, lg, shotId) => {
      const p = theme.presets.find((x) => x.id === id);
      const s = shots.find((x) => x.id === shotId);
      if (!s) throw new Error('no such shot: ' + shotId);
      if (omitted(s, p)) throw new Error(shotId + ' is not part of the ' + p.id + ' set');
      return exportOne(s, p, lg);
    },
    presetList: () => theme.presets.map((p) => ({ id: p.id, w: p.w, h: p.h, screenSet: p.screenSet })),
    shotList: (id) => {
      const p = theme.presets.find((x) => x.id === id);
      return (p ? shotsFor(p) : ordered()).map((s) => s.id);
    },
    exportAll: async () => {
      const out = [];
      for (const p of theme.presets) for (const lg of ['en', 'ar']) out.push(...(await exportPreset(p, lg)));
      return out;
    },
    flagReport: () => ordered().map((s) => ({ id: s.id, en: flagged(s.en), ar: flagged(s.ar) })),
  };

  for (const x of $('langSeg').querySelectorAll('button')) {
    x.setAttribute('aria-pressed', String(x.dataset.lang === lang));
  }
  renderControls();
  wire();
  renderGrid();
  renderBanner();
  status('Ready. ' + theme.presets.length + ' presets, ' + shots.length + ' shots, both languages.');
})();
