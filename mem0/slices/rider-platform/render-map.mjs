#!/usr/bin/env node
// Lays out docs/mem0/map-rider-platform.json as one portrait SVG, and (with
// --png) renders a PNG beside it.
//
// The picture is generated, never drawn by hand: every box on the page is a row
// in the JSON. Adding a step later means adding a row and re-running this, so
// the map can grow with the build without anyone re-placing arrows.
//
//   node docs/mem0/render-map.mjs                       # writes the .svg
//   node docs/mem0/render-map.mjs --png                 # and the .png
//   node docs/mem0/render-map.mjs --in x.json --out y   # another map
//
// No dependencies: node's standard library only, so it runs in CI as-is.

import { readFileSync, writeFileSync } from "node:fs";
import { spawnSync } from "node:child_process";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));

function arg(name, fallback) {
  const i = process.argv.indexOf(`--${name}`);
  return i > -1 && process.argv[i + 1] && !process.argv[i + 1].startsWith("--")
    ? process.argv[i + 1]
    : fallback;
}
const flag = (name) => process.argv.includes(`--${name}`);
// A very tall page at 2x passes the 16384 px some PNG decoders cap at, so the
// raster is 1.5x by default: still crisp, and readable by ordinary viewers.
const SCALE = Number(arg("scale", "1.5"));

const inPath = resolve(arg("in", resolve(here, "map-rider-platform.json")));
const outPath = resolve(arg("out", inPath.replace(/\.json$/, ".svg")));
const map = JSON.parse(readFileSync(inPath, "utf8"));

// ---- geometry -------------------------------------------------------------
const W = map.meta.width ?? 480;
const M = 16; // page margin
const CW = W - 2 * M;
const G = 80; // lane gutter: the actor label + the arrow spine
const BODY_X = M + G;
const BW = CW - G;
const PAD = 10;
const GAP = 22; // vertical air between two boxes
const SEC_GAP = 26;

// ---- type scale -----------------------------------------------------------
const T = {
  title: { size: 14.5, weight: 700, family: "sans", lh: 19 },
  call: { size: 11.5, weight: 400, family: "mono", lh: 15 },
  rule: { size: 12.5, weight: 400, family: "sans", lh: 17 },
  ref: { size: 10.5, weight: 400, family: "mono", lh: 14 },
  ar: { size: 13.5, weight: 500, family: "arabic", lh: 18 },
  lane: { size: 10, weight: 700, family: "sans", lh: 12.5 },
  secTitle: { size: 15, weight: 700, family: "sans", lh: 20 },
  secNote: { size: 12, weight: 400, family: "sans", lh: 16 },
  headTitle: { size: 21, weight: 700, family: "sans", lh: 27 },
  headSub: { size: 12.5, weight: 400, family: "sans", lh: 17 },
};

const FAMILY = {
  sans: "'Noto Sans','DejaVu Sans',sans-serif",
  mono: "'DejaVu Sans Mono',monospace",
  arabic: "'Noto Sans Arabic','Noto Sans',sans-serif",
};

// Rough advance widths. Good enough to wrap without a font library; the PNG is
// inspected after every change, and a wrong estimate shows up as an overlong
// line, never as a silently clipped one (nothing is clipped: boxes grow).
const ADV = { sans: 0.545, mono: 0.622, arabic: 0.5 };

const esc = (s) =>
  String(s ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");

// A monospaced space is a full advance; a proportional one is not.
const textWidth = (s, t) =>
  [...s].reduce(
    (w, ch) => w + (ch === " " && t.family !== "mono" ? 0.3 : 1) * ADV[t.family] * t.size,
    0
  );

// A word longer than the line (a migration path with no spaces) is broken by
// character rather than left to run off the page: nothing is ever clipped.
function breakWord(word, maxW, t) {
  const out = [];
  let chunk = "";
  for (const ch of word) {
    if (textWidth(chunk + ch, t) > maxW && chunk) {
      const cut = Math.max(
        chunk.lastIndexOf("/"),
        chunk.lastIndexOf("_"),
        chunk.lastIndexOf("."),
        chunk.lastIndexOf(":")
      );
      if (cut > 2 && cut > chunk.length * 0.4) {
        out.push(chunk.slice(0, cut + 1));
        chunk = chunk.slice(cut + 1) + ch;
      } else {
        out.push(chunk);
        chunk = ch;
      }
    } else chunk += ch;
  }
  if (chunk) out.push(chunk);
  return out;
}

function wrap(text, maxW, t) {
  const words = String(text).split(/\s+/).filter(Boolean);
  const lines = [];
  let line = "";
  for (const word of words) {
    if (textWidth(word, t) > maxW) {
      if (line) {
        lines.push(line);
        line = "";
      }
      const chunks = breakWord(word, maxW, t);
      for (let i = 0; i < chunks.length - 1; i++) lines.push(chunks[i]);
      line = chunks[chunks.length - 1];
      continue;
    }
    const next = line ? `${line} ${word}` : word;
    if (textWidth(next, t) <= maxW || !line) line = next;
    else {
      lines.push(line);
      line = word;
    }
  }
  if (line) lines.push(line);
  return lines;
}

function textLines(text, maxW, t) {
  if (!text) return [];
  return wrap(text, maxW, t).map((l) => ({ text: l, t }));
}

// ---- measure --------------------------------------------------------------
const laneById = new Map(map.lanes.map((l) => [l.id, l]));
const innerW = BW - 2 * PAD;
const ruleW = innerW;
const titleW = innerW - (map.steps.some((s) => s.kind === "decision") ? 44 : 0);

for (const step of map.steps) {
  const blocks = [];
  blocks.push({ kind: "title", lines: textLines(step.title, step.kind === "decision" ? innerW - 44 : innerW, T.title) });
  blocks.push({ kind: "call", lines: textLines(step.call, innerW, T.call) });
  blocks.push({ kind: "rule", lines: textLines(step.rule, ruleW, T.rule) });
  if (step.ar) blocks.push({ kind: "ar", lines: [{ text: step.ar, t: T.ar }] });
  blocks.push({ kind: "ref", lines: textLines(step.ref, innerW, T.ref) });
  step._blocks = blocks.filter((b) => b.lines.length);
  step._h =
    2 * PAD +
    step._blocks.reduce((h, b) => h + b.lines.length * b.lines[0].t.lh + 2, 0) +
    (step.branch ? 0 : 0);

  if (step.branch) {
    const bw = innerW - 18;
    const bl = [
      { t: T.rule, lines: textLines(step.branch.text, bw, T.rule) },
      { t: T.ref, lines: textLines(step.branch.ref, bw, T.ref) },
    ].filter((b) => b.lines.length);
    step._branch = {
      lines: bl,
      h: 8 * 2 + 14 + bl.reduce((h, b) => h + b.lines.length * b.t.lh + 2, 0),
    };
  }
}

// ---- paint ----------------------------------------------------------------
const out = [];
const push = (s) => out.push(s);

let y = M;

// header
push(`<rect x="0" y="0" width="${W}" height="100%" fill="#ffffff"/>`);
for (const line of wrap(map.meta.title, CW, T.headTitle)) {
  push(
    `<text x="${M}" y="${y + 21}" font-family="${FAMILY.sans}" font-size="${T.headTitle.size}" font-weight="700" fill="#12161c">${esc(line)}</text>`
  );
  y += T.headTitle.lh;
}
y += 2;
for (const line of wrap(map.meta.subtitle, CW, T.headSub)) {
  push(
    `<text x="${M}" y="${y + 12}" font-family="${FAMILY.sans}" font-size="${T.headSub.size}" fill="#5a6470">${esc(line)}</text>`
  );
  y += T.headSub.lh;
}
y += 10;

// legend: one chip per lane, wrapped in rows
let cx = M;
let rowH = 0;
for (const lane of map.lanes) {
  const label = lane.label;
  const w = 14 + textWidth(label, T.lane) + 12;
  if (cx + w > W - M) {
    cx = M;
    y += rowH;
    rowH = 0;
  }
  push(
    `<rect x="${cx}" y="${y + 3}" width="9" height="9" rx="2" fill="${lane.color}"/>` +
      `<text x="${cx + 14}" y="${y + 12}" font-family="${FAMILY.sans}" font-size="${T.lane.size}" font-weight="600" fill="#2a323c">${esc(label)}</text>`
  );
  cx += w;
  rowH = Math.max(rowH, 18);
}
y += rowH + 8;
push(`<line x1="${M}" y1="${y}" x2="${W - M}" y2="${y}" stroke="#d8dee6" stroke-width="1"/>`);
y += 12;

const spineX = M + G - 12;

for (const section of map.sections) {
  // section band
  y += SEC_GAP;
  const noteLines = wrap(section.note, CW - 20, T.secNote);
  const bandH = 12 + T.secTitle.lh + noteLines.length * T.secNote.lh + 8;
  push(
    `<rect x="${M}" y="${y}" width="${CW}" height="${bandH}" rx="8" fill="#eef1f5"/>` +
      `<text x="${M + 10}" y="${y + 12 + 14}" font-family="${FAMILY.sans}" font-size="${T.secTitle.size}" font-weight="700" fill="#12161c">${esc(section.title)}</text>`
  );
  let ny = y + 12 + T.secTitle.lh;
  for (const line of noteLines) {
    push(
      `<text x="${M + 10}" y="${ny + 11}" font-family="${FAMILY.sans}" font-size="${T.secNote.size}" fill="#5a6470">${esc(line)}</text>`
    );
    ny += T.secNote.lh;
  }
  y += bandH + 16;

  const steps = map.steps.filter((s) => s.section === section.id);
  for (let i = 0; i < steps.length; i++) {
    const step = steps[i];
    const lane = laneById.get(step.lane) ?? { label: step.lane, color: "#777" };
    const top = y;
    const boxH = step._h;
    const isDecision = step.kind === "decision";
    const isNote = step.kind === "note";

    // box
    const fill = isNote ? "#fbfcfd" : "#ffffff";
    const stroke = isDecision ? lane.color : "#d8dee6";
    const dash = isNote ? ` stroke-dasharray="4 3"` : "";
    push(
      `<rect x="${BODY_X}" y="${top}" width="${BW}" height="${boxH}" rx="9" fill="${fill}" stroke="${stroke}" stroke-width="${isDecision ? 1.6 : 1}"${dash}/>`
    );
    // lane bar on the left edge of the box
    push(
      `<rect x="${BODY_X}" y="${top + 6}" width="4" height="${boxH - 12}" rx="2" fill="${lane.color}"/>`
    );

    // lane label in the gutter, wrapped to the gutter width
    const laneLabel = lane.label;
    const lw = G - 26;
    const llines = wrap(laneLabel, lw, T.lane);
    let ly = top + 12;
    for (const line of llines) {
      push(
        `<text x="${M}" y="${ly + 9}" font-family="${FAMILY.sans}" font-size="${T.lane.size}" font-weight="700" fill="${lane.color}">${esc(line)}</text>`
      );
      ly += T.lane.lh;
    }
    push(
      `<text x="${M}" y="${ly + 10}" font-family="${FAMILY.mono}" font-size="10" fill="#8b95a1">${step.n}</text>`
    );

    // content
    let ty = top + PAD;
    for (const block of step._blocks) {
      const t = block.lines[0].t;
      if (block.kind === "title") {
        if (isDecision) {
          // a diamond for every decision
          const dcy = ty + T.title.lh / 2;
          const r = 15;
          push(
            `<path d="M ${BODY_X + PAD + r} ${dcy - r} L ${BODY_X + PAD + 2 * r} ${dcy} L ${BODY_X + PAD + r} ${dcy + r} L ${BODY_X + PAD} ${dcy} Z" fill="${lane.color}" fill-opacity="0.12" stroke="${lane.color}" stroke-width="1.6"/>` +
              `<text x="${BODY_X + PAD + r}" y="${dcy + 5}" text-anchor="middle" font-family="${FAMILY.sans}" font-size="14" font-weight="700" fill="${lane.color}">?</text>`
          );
        }
        const x = BODY_X + PAD + (isDecision ? 44 : 0);
        for (const line of block.lines) {
          push(
            `<text x="${x}" y="${ty + 13}" font-family="${FAMILY.sans}" font-size="${T.title.size}" font-weight="700" fill="#12161c">${esc(line.text)}</text>`
          );
          ty += T.title.lh;
        }
      } else if (block.kind === "call") {
        for (const line of block.lines) {
          push(
            `<text x="${BODY_X + PAD}" y="${ty + 11}" font-family="${FAMILY.mono}" font-size="${T.call.size}" fill="#2f3a46">${esc(line.text)}</text>`
          );
          ty += T.call.lh;
        }
        ty += 2;
      } else if (block.kind === "rule") {
        for (const line of block.lines) {
          push(
            `<text x="${BODY_X + PAD}" y="${ty + 12}" font-family="${FAMILY.sans}" font-size="${T.rule.size}" fill="#39434f">${esc(line.text)}</text>`
          );
          ty += T.rule.lh;
        }
      } else if (block.kind === "ar") {
        push(
          // Arabic is right-aligned by anchor, not by direction: a direction
          // attribute makes Chrome push the run off the right edge of the box.
          `<text x="${BODY_X + BW - PAD}" y="${ty + 12}" text-anchor="end" font-family="${FAMILY.arabic}" font-size="${T.ar.size}" font-weight="500" fill="#7a4a12">${esc(block.lines[0].text)}</text>`
        );
        ty += T.ar.lh;
      } else if (block.kind === "ref") {
        for (const line of block.lines) {
          push(
            `<text x="${BODY_X + PAD}" y="${ty + 10}" font-family="${FAMILY.mono}" font-size="${T.ref.size}" fill="#8b95a1">${esc(line.text)}</text>`
          );
          ty += T.ref.lh;
        }
      }
      ty += 2;
    }

    // the branch: what the other way out of a decision does
    if (step.branch) {
      const bh = step._branch.h;
      const bx = BODY_X + 18;
      const by = top + boxH + 10;
      push(
        `<rect x="${bx}" y="${by}" width="${innerW - 18}" height="${bh}" rx="7" fill="#fdf8f4" stroke="${lane.color}" stroke-width="1" stroke-dasharray="4 3"/>`
      );
      push(
        `<rect x="${bx - 6}" y="${by - 8}" width="46" height="16" rx="4" fill="${lane.color}"/>` +
          `<text x="${bx + 17}" y="${by + 4}" text-anchor="middle" font-family="${FAMILY.sans}" font-size="10" font-weight="700" fill="#ffffff">${esc(step.branch.label.toUpperCase())}</text>`
      );
      let byy = by + 8;
      for (const b of step._branch.lines) {
        for (const line of b.lines) {
          push(
            `<text x="${bx + 8}" y="${byy + 11}" font-family="${FAMILY[b.t.family]}" font-size="${b.t.size}" fill="${b.t === T.ref ? "#8b95a1" : "#39434f"}">${esc(line.text)}</text>`
          );
          byy += b.t.lh;
        }
        byy += 2;
      }
      step._totalH = boxH + 10 + bh;
      step._endY = by + bh;
    } else {
      step._totalH = boxH;
      step._endY = top + boxH;
    }

    // the arrow down to the next box, in the spine
    const next = steps[i + 1];
    if (next) {
      const from = step._endY + 3;
      const to = step._endY + GAP - 5;
      const color = (laneById.get(next.lane) ?? lane).color;
      push(
        `<line x1="${spineX}" y1="${from}" x2="${spineX}" y2="${to}" stroke="${color}" stroke-width="1.6"/>` +
          `<path d="M ${spineX - 4} ${to - 5} L ${spineX} ${to} L ${spineX + 4} ${to - 5}" fill="none" stroke="${color}" stroke-width="1.6"/>`
      );
    }

    y = step._endY + GAP;
  }
}

// footer: how the page is kept alive
y += 6;
push(`<line x1="${M}" y1="${y}" x2="${W - M}" y2="${y}" stroke="#d8dee6" stroke-width="1"/>`);
y += 14;
for (const line of wrap(map.meta.howToEdit, CW, T.secNote)) {
  push(
    `<text x="${M}" y="${y + 11}" font-family="${FAMILY.sans}" font-size="${T.secNote.size}" fill="#5a6470">${esc(line)}</text>`
  );
  y += T.secNote.lh;
}
y += M;

const height = Math.ceil(y);
const svg = `<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${height}" viewBox="0 0 ${W} ${height}" role="img" aria-label="${esc(map.meta.title)}">
<title>${esc(map.meta.title)}</title>
${out.join("\n")}
</svg>
`;
writeFileSync(outPath, svg);
console.log(`svg  ${outPath}  ${W}x${height}`);

if (flag("png")) {
  const png = outPath.replace(/\.svg$/, ".png");
  const r = spawnSync(
    "google-chrome",
    [
      "--headless=new",
      "--disable-gpu",
      "--no-sandbox",
      "--hide-scrollbars",
      `--force-device-scale-factor=${SCALE}`,
      `--window-size=${W},${height}`,
      `--screenshot=${png}`,
      `file://${outPath}`,
    ],
    { stdio: "pipe" }
  );
  if (r.status !== 0) {
    console.error(String(r.stderr || r.stdout || "chrome failed"));
    process.exit(1);
  }
  console.log(`png  ${png}`);
}
