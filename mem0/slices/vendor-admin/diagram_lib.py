#!/usr/bin/env python3
"""Builds the vendor/admin flow diagram as a portrait SVG, then a PNG from it."""
import math, subprocess, sys

W = 780
MARGIN = 18
GAP_LANE = 12

COL = {
    'customer': ('#1d4ed8', '#eaf0ff'),
    'vendor':   ('#b45309', '#fff6e8'),
    'rider':    ('#0f766e', '#e6f6f4'),
    'admin':    ('#6d28d9', '#f3edff'),
    'money':    ('#15803d', '#eaf7ee'),
    'system':   ('#475569', '#f1f5f9'),
}
LANE_LABEL = {
    'customer': 'CUSTOMER', 'vendor': 'VENDOR (shop)', 'rider': 'RIDER',
    'admin': 'ADMIN (console)', 'money': 'MONEY (ledger)',
}

T_TITLE = 23
T_CALL = 15
T_AR = 17
T_NUM = 17
T_EDGE = 14
T_LANE = 19
T_PANEL = 25
T_BODY = 17

def esc(s):
    return (s.replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;'))

def cw(ch, size):
    if ch in ' ':
        return size * 0.28
    if ch.isdigit():
        return size * 0.56
    if ch in 'ilj.,:;\'|!':
        return size * 0.28
    if ch in 'mwMW':
        return size * 0.85
    if ord(ch) > 0x5ff:  # arabic and friends
        return size * 0.50
    if ch.isupper():
        return size * 0.63
    return size * 0.53

def wrap(text, size, width, mono=False):
    if '\n' in text:
        out = []
        for part in text.split('\n'):
            out.extend(wrap(part, size, width, mono))
        return out
    if mono:
        # monospace: every glyph is the same width, measured generously
        per = size * 0.605
        maxc = max(1, int(width / per))
        words = text.split()
        lines, cur = [], ''
        for w in words:
            trial = (cur + ' ' + w).strip()
            if len(trial) <= maxc or not cur:
                cur = trial
            else:
                lines.append(cur); cur = w
        if cur: lines.append(cur)
        out = []
        for ln in lines:
            while len(ln) > maxc:
                cut = maxc
                for i in range(maxc, max(1, maxc - 8), -1):
                    if ln[i - 1] in '_(/':
                        cut = i
                        break
                out.append(ln[:cut]); ln = ln[cut:]
            out.append(ln)
        return out
    words = text.split()
    lines, cur = [], ''
    for w in words:
        trial = (cur + ' ' + w).strip()
        if sum(cw(c, size) for c in trial) <= width or not cur:
            cur = trial
        else:
            lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    # break a single overlong word
    out = []
    for ln in lines:
        if sum(cw(c, size) for c in ln) <= width:
            out.append(ln)
        else:
            buf = ''
            for ch in ln:
                if sum(cw(c, size) for c in buf + ch) > width and buf:
                    out.append(buf); buf = ch
                else:
                    buf += ch
            if buf: out.append(buf)
    return out

class Node:
    def __init__(self, nid, lane, num, title, call=None, ar=None, kind='step', actor=None):
        self.id, self.lane, self.num = nid, lane, num
        self.title, self.call, self.ar = title, call, ar
        self.kind = kind            # step | decision | note
        self.actor = actor or lane  # colour key
        self.x = self.y = self.w = self.h = 0
    @property
    def cx(self): return self.x + self.w / 2
    @property
    def cy(self): return self.y + self.h / 2

class Panel:
    def __init__(self, title, subtitle, lanes, rows, edges, weights=None):
        self.title, self.subtitle, self.lanes = title, subtitle, lanes
        self.weights = weights
        self.rows, self.edges = rows, edges   # rows: list of dict lane->Node
        self.nodes = {}
        self.y0 = 0

class SVG:
    def __init__(self):
        self.parts = []
        self.markers = set()
    def add(self, s): self.parts.append(s)
    def text(self, x, y, s, size=T_BODY, fill='#111827', anchor='start', weight='normal', family='sans', opacity=1):
        fam = ("font-family=\"'Noto Sans', 'DejaVu Sans', Arial, sans-serif\"" if family == 'sans'
               else "font-family=\"'DejaVu Sans Mono', 'Courier New', monospace\"")
        self.add(f'<text x="{x:.1f}" y="{y:.1f}" font-size="{size}" fill="{fill}" text-anchor="{anchor}" '
                 f'font-weight="{weight}" {fam} opacity="{opacity}">{esc(s)}</text>')
    def rect(self, x, y, w, h, fill, stroke, rx=10, sw=2, dash=None):
        d = f' stroke-dasharray="{dash}"' if dash else ''
        self.add(f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" rx="{rx}" '
                 f'fill="{fill}" stroke="{stroke}" stroke-width="{sw}"{d}/>')
    def line(self, pts, color, width=2, dash=None, marker=True):
        d = f' stroke-dasharray="{dash}"' if dash else ''
        m = f' marker-end="url(#ah-{color.strip("#")})"' if marker else ''
        if marker: self.markers.add(color)
        p = ' '.join(f'{x:.1f},{y:.1f}' for x, y in pts)
        self.add(f'<polyline points="{p}" fill="none" stroke="{color}" stroke-width="{width}" '
                 f'stroke-linejoin="round" stroke-linecap="round"{d}{m}/>')
    def diamond(self, cx, cy, w, h, fill, stroke):
        self.add(f'<polygon points="{cx:.1f},{cy-h/2:.1f} {cx+w/2:.1f},{cy:.1f} {cx:.1f},{cy+h/2:.1f} {cx-w/2:.1f},{cy:.1f}" '
                 f'fill="{fill}" stroke="{stroke}" stroke-width="2.4"/>')

def node_height(n, lane_w):
    inner = lane_w - 30
    if n.kind == 'decision':
        tl = wrap(n.title, T_TITLE - 2, inner - 30)
        return 40 + max(2, len(tl)) * 20
    lines = wrap(n.title, T_TITLE, inner)
    csz = T_CALL if lane_w >= 205 else T_CALL - 1.6
    call_lines = wrap(n.call, csz, inner, mono=True) if n.call else []
    h = 20 + len(lines) * (T_TITLE + 4)
    if call_lines: h += 3 + len(call_lines) * (csz + 4)
    if n.ar: h += 4 + len(wrap(n.ar, T_AR, inner)) * (T_AR + 3)
    return h + 10

def build_panel(svg, panel, y_start):
    panel.nodes = {}
    for r in panel.rows:
        for n in r.values():
            if n: panel.nodes[n.id] = n
    lanes = panel.lanes
    n = len(lanes)
    weights = panel.weights or [1] * n
    total = sum(weights)
    avail = W - 2 * MARGIN - (n - 1) * GAP_LANE
    widths = [avail * w / total for w in weights]
    lane_x, acc = {}, MARGIN
    for k, wd in zip(lanes, widths):
        lane_x[k] = acc
        acc += wd + GAP_LANE
    lane_w = min(widths)

    y = y_start
    # panel title
    svg.text(MARGIN, y + 18, panel.title, T_PANEL, '#0f172a', weight='bold')
    y += 26
    if panel.subtitle:
        for ln in wrap(panel.subtitle, T_BODY - 2, W - 2 * MARGIN):
            svg.text(MARGIN, y + 14, ln, T_BODY - 2, '#475569')
            y += 21
    y += 8
    # lane headers
    for k, wd in zip(lanes, widths):
        c, f = COL[k]
        svg.rect(lane_x[k], y, wd, 30, f, c, rx=8, sw=2)
        svg.text(lane_x[k] + wd / 2, y + 20, LANE_LABEL[k], T_LANE - 2, c, anchor='middle', weight='bold')
    y += 40
    panel.lane_y = y

    # rows
    for row in panel.rows:
        heights = [node_height(row[k], widths[i]) if row.get(k) else 0 for i, k in enumerate(lanes)]
        rh = max(heights) if heights else 0
        for i, k in enumerate(lanes):
            nd = row.get(k)
            if not nd: continue
            nd.x = lane_x[k] + 8
            nd.w = widths[i] - 16
            nd.y = y + (rh - node_height(nd, nd.w + 16)) / 2
            nd.h = node_height(nd, nd.w + 16)
        y += rh + 38
    panel.y_end = y - 18
    for k, wd in zip(lanes, widths):
        c, f = COL[k]
        svg.add(f'<rect x="{lane_x[k]:.1f}" y="{panel.lane_y-6:.1f}" width="{wd:.1f}" '
                f'height="{panel.y_end-panel.lane_y+6:.1f}" rx="10" fill="{f}" opacity="0.42"/>')
    return y

def draw_node(svg, nd):
    c, f = COL[nd.actor]
    if nd.kind == 'decision':
        dw = min(nd.w, 206)
        svg.diamond(nd.cx, nd.cy, dw, nd.h, '#fffbeb', '#b45309')
        lines = wrap(nd.title, T_TITLE - 2, dw - 50)
        ty = nd.cy - (len(lines) - 1) * 10.5 + 6
        for ln in lines:
            svg.text(nd.cx, ty, ln, T_TITLE - 2, '#78350f', anchor='middle', weight='bold')
            ty += 21
        if nd.num:
            svg.add(f'<circle cx="{nd.cx-dw/2-2:.1f}" cy="{nd.cy:.1f}" r="13" fill="#b45309"/>')
            svg.text(nd.cx - dw/2 - 2, nd.cy + 5.5, str(nd.num), T_NUM - 1, '#ffffff', anchor='middle', weight='bold')
        return
    dash = '6 4' if nd.actor == 'system' else None
    svg.rect(nd.x, nd.y, nd.w, nd.h, f, c, rx=10, sw=2.2, dash=dash)
    inner = nd.w - 26
    ty = nd.y + 22
    for ln in wrap(nd.title, T_TITLE, inner):
        svg.text(nd.x + 13, ty, ln, T_TITLE, '#0f172a', weight='bold')
        ty += T_TITLE + 4
    if nd.call:
        ty += 2
        csz = T_CALL if nd.w + 16 >= 205 else T_CALL - 1.6
        for ln in wrap(nd.call, csz, inner, mono=True):
            svg.text(nd.x + 13, ty, ln, csz, c, family='mono')
            ty += csz + 4
    if nd.ar:
        ty += 3
        for ln in wrap(nd.ar, T_AR, inner):
            svg.text(nd.x + 13, ty + 2, ln, T_AR, '#334155')
            ty += T_AR + 3
    if nd.num:
        svg.add(f'<circle cx="{nd.x+16:.1f}" cy="{nd.y-6:.1f}" r="13" fill="{c}"/>')
        svg.text(nd.x + 16, nd.y - 0.5, str(nd.num), T_NUM - 1, '#ffffff', anchor='middle', weight='bold')

def draw_edge(svg, a, b, label=None, kind='auto', dash=None, side='auto'):
    ca = COL[a.actor][0]
    color = '#334155'
    arrow = kind not in ('dashed',)
    if kind == 'row':
        yy = (max(a.y, b.y) + min(a.y + a.h, b.y + b.h)) / 2
        if b.x > a.x:
            pts = [(a.x + a.w, yy), (b.x, yy)]
        else:
            pts = [(a.x, yy), (b.x + b.w, yy)]
        svg.line(pts, color, 1.9, marker=True)
        if label:
            tw = sum(cw(c, T_EDGE) for c in label) + 8
            lx = (pts[0][0] + pts[1][0]) / 2
            svg.add(f'<rect x="{lx-tw/2:.1f}" y="{yy-T_EDGE+1:.1f}" width="{tw:.1f}" height="{T_EDGE+5:.1f}" fill="#ffffff" opacity="0.92"/>')
            svg.text(lx, yy - 4, label, T_EDGE, '#334155', anchor='middle', weight='bold')
        return
    if kind == 'offset':
        off = 26
        pts = [(a.cx, a.y + a.h), (a.cx, a.y + a.h + 16), (a.cx + off, a.y + a.h + 16), (a.cx + off, b.y)]
        svg.line(pts, color, 1.9, marker=True)
        if label:
            tw = sum(cw(c, T_EDGE) for c in label) + 8
            lx, ly = a.cx + off + tw / 2 - 2, a.y + a.h + 34
            svg.add(f'<rect x="{lx-tw/2:.1f}" y="{ly-T_EDGE+1:.1f}" width="{tw:.1f}" height="{T_EDGE+5:.1f}" fill="#ffffff" opacity="0.92"/>')
            svg.text(lx, ly, label, T_EDGE, '#334155', anchor='middle', weight='bold')
        return
    if kind == 'dashed':
        dash = dash or '5 5'
    if kind in ('gutter', 'gutter_r'):
        gx = a.x - 5 if kind == 'gutter' else a.x + a.w + 5
        tx = b.x if kind == 'gutter' else b.x + b.w
        pts = [(gx, a.y + a.h), (gx, b.y + b.h / 2), (tx, b.y + b.h / 2)]
        svg.line(pts, color, 1.8, dash='5 5', marker=True)
        if label:
            tw = sum(cw(c, T_EDGE) for c in label) + 8
            ly = b.cy - 10
            svg.add(f'<rect x="{gx-2:.1f}" y="{ly-T_EDGE+1:.1f}" width="{tw:.1f}" height="{T_EDGE+5:.1f}" fill="#ffffff" opacity="0.92"/>')
            svg.text(gx + 2, ly, label, T_EDGE, '#334155', weight='bold')
        return
    pts = []
    if a.lane == b.lane and b.y > a.y:
        pts = [(a.cx, a.y + a.h), (b.cx, b.y)]
        lx, ly = a.cx + 9, a.y + a.h + 16
    elif abs(a.y - b.y) < 4 and a.lane != b.lane:
        if b.cx > a.cx:
            pts = [(a.x + a.w, a.cy), (b.x, b.cy)]
            lx, ly = (a.x + a.w + b.x) / 2, a.cy - 8
        else:
            pts = [(a.x, a.cy), (b.x + b.w, b.cy)]
            lx, ly = (a.x + b.x + b.w) / 2, a.cy - 8
    else:
        # elbow: down, across, down
        ymid = a.y + a.h + 20 if b.y > a.y + a.h else a.y - 20
        if b.y >= a.y + a.h:
            pts = [(a.cx, a.y + a.h), (a.cx, ymid), (b.cx, ymid), (b.cx, b.y)]
            lx, ly = (a.cx + b.cx) / 2, ymid - 6
        else:
            pts = [(a.cx, a.y), (a.cx, ymid), (b.cx, ymid), (b.cx, b.y + b.h)]
            lx, ly = (a.cx + b.cx) / 2, ymid - 6
    svg.line(pts, color, 1.9, dash=dash, marker=arrow)
    if label:
        tw = sum(cw(c, T_EDGE) for c in label) + 8
        svg.add(f'<rect x="{lx-tw/2:.1f}" y="{ly-T_EDGE+1:.1f}" width="{tw:.1f}" height="{T_EDGE+5:.1f}" fill="#ffffff" opacity="0.92"/>')
        svg.text(lx, ly, label, T_EDGE, '#334155', anchor='middle', weight='bold')

def draw_state_block(svg, y, C):
    """The part's life: one chain, the actors who set each step, the three exits."""
    x = MARGIN
    svg.text(x, y + 22, C.STATE_TITLE, T_PANEL, '#0f172a', weight='bold')
    y += 34
    for ln in wrap(C.STATE_NOTE, T_BODY - 1, W - 2 * MARGIN):
        svg.text(x, y + 14, ln, T_BODY - 1, '#475569'); y += 22
    y += 8
    chain = C.STATE_CHAIN
    bx, bw, bh, gap = x + 20, 196, 38, 8
    for i, (code, actor, note) in enumerate(chain):
        c, f = COL[actor]
        yy = y + i * (bh + gap)
        svg.rect(bx, yy, bw, bh, f, c, rx=8, sw=2.2)
        svg.text(bx + 12, yy + 25, code, 18, '#0f172a', weight='bold', family='mono')
        svg.text(bx + bw + 14, yy + 24, note, 15, '#334155')
    y = y + 7 * (bh + gap) + 6
    svg.text(x, y + 12, 'the three exits, all final', 15.5, '#475569', weight='bold')
    y += 22
    exits = C.STATE_EXITS
    for i, (code, actor, note) in enumerate(exits):
        c, f = COL[actor]
        ex = x + 20 + i * 244
        svg.rect(ex, y, 132, 34, f, c, rx=8, sw=2.2)
        svg.text(ex + 10, y + 23, code, 17, '#0f172a', weight='bold', family='mono')
        for j, ln in enumerate(wrap(note, 13.5, 226)):
            svg.text(ex, y + 52 + j * 17, ln, 13.5, '#334155')
    y += 34 + 44
    for ln in wrap(C.STATE_TAIL, 14, W - 2 * MARGIN - 20):
        svg.text(x + 20, y + 10, ln, 14, '#475569'); y += 18
    return y + 20


