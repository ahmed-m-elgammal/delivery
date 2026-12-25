#!/usr/bin/env python3
"""Lays out the vendor/admin diagram and writes the SVG, then the PNG.

    python3 build.py                     # content_vendor_admin.py -> svg + png
    python3 build.py other_content.py    # a second slice, same engine

The content file holds the rows, the lanes and the edges. This file only draws.
Nothing here knows what a shop or a refusal is.
"""
import importlib.util
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import diagram_lib as L


def render(C, out_svg):
    svg = L.SVG()
    y = 0
    for ln in L.wrap(C.TITLE, 30, L.W - 2 * L.MARGIN):
        svg.text(L.MARGIN, y + 36, ln, 30, '#0f172a', weight='bold'); y += 36
    y += 18
    for ln in L.wrap(C.SUBTITLE, 19, L.W - 2 * L.MARGIN):
        svg.text(L.MARGIN, y + 16, ln, 19, '#334155'); y += 26
    y += 8
    lx = L.MARGIN
    for k in ['customer', 'vendor', 'rider', 'admin', 'money', 'system']:
        c, f = L.COL[k]
        label = {'customer': 'customer', 'vendor': 'vendor', 'rider': 'rider', 'admin': 'admin',
                 'money': 'money', 'system': 'automatic'}[k]
        wlab = 24 + sum(L.cw(ch, 15) for ch in label)
        svg.rect(lx, y, 26, 20, f, c, rx=6, sw=2, dash=('6 4' if k == 'system' else None))
        svg.text(lx + 34, y + 15, label, 15, '#334155')
        lx += 34 + wlab
    y += 32
    for ln in L.wrap('Numbers match the numbered walkthrough. Diamonds are decisions. '
                     'Boxes name the call they make.', 15.5, L.W - 2 * L.MARGIN):
        svg.text(L.MARGIN, y + 14, ln, 15.5, '#475569'); y += 20
    y += 22

    y = L.draw_state_block(svg, y, C)

    for p in C.build(L.Node, L.Panel):
        y = L.build_panel(svg, p, y + 6)
        for nd in p.nodes.values():
            L.draw_node(svg, nd)
        for a, b, lab, kind in p.edges:
            L.draw_edge(svg, p.nodes[a], p.nodes[b], lab, kind)
        y = p.y_end + 26

    y += 4
    for ln in L.wrap(C.FOOTER, 14, L.W - 2 * L.MARGIN):
        svg.text(L.MARGIN, y, ln, 14, '#64748b'); y += 18
    y += 10
    h = int(y)

    defs = ''.join(
        f'<marker id="ah-{c.strip("#")}" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="6.5" '
        f'markerHeight="6.5" orient="auto-start-reverse"><path d="M 0 0 L 10 5 L 0 10 z" fill="{c}"/></marker>'
        for c in svg.markers)
    body = '\n'.join(svg.parts)
    with open(out_svg, 'w') as fh:
        fh.write(f'<svg xmlns="http://www.w3.org/2000/svg" width="{L.W}" height="{h}" '
                 f'viewBox="0 0 {L.W} {h}"><defs>{defs}</defs>'
                 f'<rect width="{L.W}" height="{h}" fill="#ffffff"/>\n{body}\n</svg>\n')
    return h


def png(svg_path, png_path, height):
    """Chrome headless renders the SVG at 2x so a phone can pinch into it."""
    cmd = ['google-chrome', '--headless=new', '--no-sandbox', '--disable-gpu', '--hide-scrollbars',
           '--force-device-scale-factor=2', f'--window-size={L.W},{height}',
           f'--screenshot={png_path}', 'file://' + os.path.abspath(svg_path)]
    subprocess.run(cmd, check=True, capture_output=True)


if __name__ == '__main__':
    mod_path = sys.argv[1] if len(sys.argv) > 1 else 'content_vendor_admin.py'
    name = os.path.splitext(os.path.basename(mod_path))[0]
    spec = importlib.util.spec_from_file_location(name, mod_path)
    C = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(C)
    stem = os.path.splitext(os.path.basename(mod_path))[0].replace('content_', '')
    svg_path = os.path.join(HERE, stem + '-flow.svg')
    png_path = svg_path.replace('.svg', '.png')
    h = render(C, svg_path)
    print('svg', svg_path, L.W, 'x', h)
    # The PNG is for a person's screen; the site inlines the SVG. Skip it when
    # nothing can rasterise, so the build runs on a bare CI runner.
    if os.environ.get('MEM0_NO_PNG') != '1' and shutil.which('google-chrome'):
        png(svg_path, png_path, h + 40)
        print('png', png_path)
