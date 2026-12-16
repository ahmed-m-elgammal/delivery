// One composition, drawn as SVG. The SVG is the artifact: it carries the
// screen, the caption and the font as data, so rasterising it at any pixel
// size is exact and needs no library.
//
// Geometry is expressed as fractions of the canvas, so a preset only has to
// name its pixel size and its screen set.
(function () {
  const esc = (s) =>
    String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');

  function headlineBlock(shot, theme, lang, sw, sh) {
    const g = theme.geometry;
    const c = theme.colors;
    const rtl = lang === 'ar';
    const lines = String(shot[lang] || '').split('\n');
    const bandTop = g.headlineTop * sh;
    const bandH = g.headlineHeight * sh;
    // the band is the hard limit: a caption that would not fit is shrunk to it
    const wanted = (rtl ? g.headlineSizeAr : g.headlineSizeEn) * sh;
    const size = Math.min(wanted, bandH / lines.length / g.headlineLineHeight);
    const lh = size * g.headlineLineHeight;
    const blockH = lines.length * lh;
    const first = bandTop + (bandH - blockH) / 2 + lh / 2;
    const cx = sw / 2;
    const tracking = (rtl ? g.headlineTrackingAr : g.headlineTrackingEn) * (sw / 430);
    const spans = lines
      .map(
        (line, i) =>
          `<tspan x="${cx}" y="${(first + i * lh).toFixed(2)}">${esc(line)}</tspan>`,
      )
      .join('');
    return (
      `<text text-anchor="middle" dominant-baseline="central" ` +
      `direction="${rtl ? 'rtl' : 'ltr'}" ` +
      `font-family="Cairo" font-weight="700" font-size="${size.toFixed(2)}" ` +
      `letter-spacing="${tracking.toFixed(2)}" fill="${c.headline}" ` +
      `filter="url(#captionShadow)">${spans}</text>`
    );
  }

  function lockup(theme, lang, sw, sh) {
    const g = theme.geometry;
    const c = theme.colors;
    const rtl = lang === 'ar';
    const padX = g.padX * sw;
    const markH = g.markHeight * sh;
    const markW = markH * window.STUDIO_ASSETS.markAspect;
    const gap = g.lockupGap * sw;
    const wordSize = g.wordSize * sh;
    const y = g.lockupTop * sh;
    const markX = rtl ? sw - padX - markW : padX;
    const wordX = rtl ? sw - padX - markW - gap : padX + markW + gap;
    const anchor = 'start';
    return (
      `<image x="${markX.toFixed(2)}" y="${y.toFixed(2)}" width="${markW.toFixed(2)}" height="${markH.toFixed(2)}" ` +
      `href="${window.STUDIO_ASSETS.mark}" preserveAspectRatio="xMidYMid meet"/>` +
      `<text x="${wordX.toFixed(2)}" y="${(y + markH / 2).toFixed(2)}" text-anchor="${anchor}" ` +
      `dominant-baseline="central" direction="${rtl ? 'rtl' : 'ltr'}" ` +
      `font-family="Cairo" font-weight="700" font-size="${wordSize.toFixed(2)}" fill="${c.wordmark}">` +
      `${esc(rtl ? 'ماركتك' : 'Marketak')}</text>`
    );
  }

  // The feature graphic has no screen: Play wants brand and promise, and warns
  // against device imagery there.
  function featureSVG(shot, theme, lang, preset) {
    const sw = preset.screenW;
    const sh = preset.screenH;
    const c = theme.colors;
    const rtl = lang === 'ar';
    const lines = String(shot[lang] || '').split('\n');
    const size = Math.min(sw, sh) * 0.105;
    const lh = size * 1.28;
    const startY = sh / 2 - ((lines.length - 1) * lh) / 2 + 8;
    const spans = lines
      .map((l, i) => `<tspan x="${sw * 0.5}" y="${(startY + i * lh).toFixed(2)}">${esc(l)}</tspan>`)
      .join('');
    return `<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="${preset.w}" height="${preset.h}" viewBox="0 0 ${sw} ${sh}">
<defs>
<linearGradient id="field" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="${c.fieldFrom}"/><stop offset="${c.fieldMidStop}" stop-color="${c.fieldMid}"/><stop offset="1" stop-color="${c.fieldTo}"/></linearGradient>
<radialGradient id="glow" cx="0.5" cy="0.4" r="0.8"><stop offset="0" stop-color="${c.glow}" stop-opacity="${c.glowAlpha}"/><stop offset="1" stop-color="${c.glow}" stop-opacity="0"/></radialGradient>
<style>@font-face{font-family:Cairo;src:url('${window.STUDIO_ASSETS.font}') format('${window.STUDIO_ASSETS.fontFormat}');font-weight:700;font-style:normal}</style>
<filter id="captionShadow" x="-20%" y="-40%" width="140%" height="200%"><feDropShadow dx="0" dy="2" stdDeviation="6" flood-color="#000" flood-opacity="0.18"/></filter>
</defs>
<rect width="${sw}" height="${sh}" fill="url(#field)"/>
<rect width="${sw}" height="${sh}" fill="url(#glow)"/>
${lockup(theme, lang, sw, sh)}
<text text-anchor="middle" dominant-baseline="central" direction="${rtl ? 'rtl' : 'ltr'}" font-family="Cairo" font-weight="700" font-size="${size.toFixed(2)}" fill="${c.headline}" filter="url(#captionShadow)">${spans}</text>
</svg>`;
  }

  function composeSVG(shot, theme, preset, lang, screens) {
    const sw = preset.screenW;
    const sh = preset.screenH;
    const g = theme.geometry;
    const c = theme.colors;
    const rtl = lang === 'ar';
    if (!preset.screenSet) return featureSVG(shot, theme, lang, preset);

    const screen = screens[preset.screenSet] && screens[preset.screenSet][lang] && screens[preset.screenSet][lang][shot.screen];
    if (!screen) throw new Error('no screen for ' + preset.screenSet + '/' + lang + '/' + shot.screen);

    const pw = sw * g.phoneScale;
    const ph = sh * g.phoneScale;
    const px = (sw - pw) / 2;
    const py = g.phoneTop * sh;
    const r = g.corner * sw;

    return `<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="${preset.w}" height="${preset.h}" viewBox="0 0 ${sw} ${sh}">
<defs>
<linearGradient id="field" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="${c.fieldFrom}"/><stop offset="${c.fieldMidStop}" stop-color="${c.fieldMid}"/><stop offset="1" stop-color="${c.fieldTo}"/></linearGradient>
<radialGradient id="glow" cx="0.5" cy="${theme.glow.centerY}" r="${theme.glow.radius}"><stop offset="0" stop-color="${c.glow}" stop-opacity="${c.glowAlpha}"/><stop offset="1" stop-color="${c.glow}" stop-opacity="0"/></radialGradient>
<clipPath id="phoneClip"><rect x="${px.toFixed(2)}" y="${py.toFixed(2)}" width="${pw.toFixed(2)}" height="${ph.toFixed(2)}" rx="${r.toFixed(2)}"/></clipPath>
<filter id="phoneShadow" x="-30%" y="-30%" width="160%" height="160%"><feDropShadow dx="0" dy="${c.shadowDy}" stdDeviation="${(c.shadowBlur / 2).toFixed(1)}" flood-color="${c.shadow}"/></filter>
<filter id="captionShadow" x="-20%" y="-40%" width="140%" height="200%"><feDropShadow dx="0" dy="2" stdDeviation="6" flood-color="#000" flood-opacity="0.18"/></filter>
<style>@font-face{font-family:Cairo;src:url('${window.STUDIO_ASSETS.font}') format('${window.STUDIO_ASSETS.fontFormat}');font-weight:700;font-style:normal}</style>
</defs>
<rect width="${sw}" height="${sh}" fill="url(#field)"/>
<rect width="${sw}" height="${sh}" fill="url(#glow)"/>
${lockup(theme, lang, sw, sh)}
${headlineBlock(shot, theme, lang, sw, sh)}
<rect x="${px.toFixed(2)}" y="${py.toFixed(2)}" width="${pw.toFixed(2)}" height="${ph.toFixed(2)}" rx="${r.toFixed(2)}" fill="${c.frame}" filter="url(#phoneShadow)"/>
<image x="${px.toFixed(2)}" y="${py.toFixed(2)}" width="${pw.toFixed(2)}" height="${ph.toFixed(2)}" preserveAspectRatio="none" clip-path="url(#phoneClip)" href="${screen}"/>
</svg>`;
  }

  window.composeSVG = composeSVG;
})();
