#!/usr/bin/env python3
"""mem0: build the site from the slices.

    python3 mem0/build.py              # run each slice's build, then write site/
    python3 mem0/build.py --no-build   # only re-render the site from what is on disk

A slice is a folder in mem0/slices/ with a slice.json in it:

    {"id": "customer",
     "title": "The customer's side",
     "subtitle": "One line under the title.",
     "order": 1,
     "build": ["python3", "gen.py"],      # optional: how to regenerate this slice
     "drawing": "customer-journey.svg",   # relative to the slice folder
     "walkthrough": "walkthrough.md"}

Drop a folder in, give it a slice.json, run this, and the site has one more page.
Nothing here knows what a shop, a rider or a refusal is: it reads what a slice
declares and lays it out.

The output in site/ is plain static files. No framework, no build at page load.
"""
import html
import json
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SLICES = os.path.join(HERE, "slices")
SITE = os.path.join(HERE, "site")
ASSETS = os.path.join(HERE, "assets")

SITE_TITLE = "mem0"
SITE_LEDE = ("Marketak, drawn as a living map. One page per slice of the app: the diagram, and the "
             "numbered walkthrough of every step, the call it makes and the rule that decides it. "
             "Both live beside the slice in the repository, and both are meant to be edited.")
REPO = "https://github.com/ahmed-m-elgammal/delivery"
README = REPO + "/blob/main/mem0/README.md"


def die(msg):
    sys.stderr.write("mem0: " + msg + "\n")
    raise SystemExit(1)


# ---------------------------------------------------------------- slices
def discover():
    out = []
    for name in sorted(os.listdir(SLICES)):
        d = os.path.join(SLICES, name)
        cfg = os.path.join(d, "slice.json")
        if not os.path.isfile(cfg):
            continue
        with open(cfg) as fh:
            s = json.load(fh)
        s.setdefault("id", name)
        s.setdefault("order", 99)
        s.setdefault("title", name)
        s.setdefault("subtitle", "")
        s.setdefault("walkthrough", "walkthrough.md")
        s["dir"] = d
        if not s.get("drawing"):
            die("%s: slice.json needs a \"drawing\" (the SVG its build writes)" % name)
        out.append(s)
    if not out:
        die("no slices found in %s" % SLICES)
    return sorted(out, key=lambda s: (s["order"], s["id"]))


def run_builds(slices, run=True):
    for s in slices:
        cmd = s.get("build")
        if not run or not cmd:
            continue
        print("build %-16s %s" % (s["id"], " ".join(cmd)))
        env = dict(os.environ, MEM0_NO_PNG="1")
        r = subprocess.run(cmd, cwd=s["dir"], env=env)
        if r.returncode:
            die("the build for %s failed (exit %d)" % (s["id"], r.returncode))


# ---------------------------------------------------------------- markdown
def inline(t):
    t = html.escape(t, quote=False)
    codes = []

    def keep(m):
        codes.append(m.group(1))
        return "\x00%d\x00" % (len(codes) - 1)

    t = re.sub(r"`([^`]+)`", keep, t)
    t = re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", t)
    t = re.sub(r"(?<![\w*])\*([^*\n]+)\*(?![\w*])", r"<em>\1</em>", t)
    t = re.sub(r"\[([^\]]+)\]\((https?://[^)\s]+)\)", r'<a href="\2" rel="noopener">\1</a>', t)
    t = re.sub(r"\x00(\d+)\x00", lambda m: "<code>" + codes[int(m.group(1))] + "</code>", t)
    return t


def cells(line):
    return [c.strip() for c in line.strip().strip("|").split("|")]


def is_table_start(lines, i):
    return (lines[i].lstrip().startswith("|") and i + 1 < len(lines)
            and re.match(r"^\s*\|?[\s:|-]+\|?\s*$", lines[i + 1])
            and "-" in lines[i + 1])


def markdown(md):
    """Return (html, sections). Sections are the h2 headings, in order."""
    lines = md.replace("\r\n", "\n").split("\n")
    out, sections, i = [], [], 0
    while i < len(lines):
        ln = lines[i]
        s = ln.strip()
        if not s:
            i += 1
            continue
        if s.startswith("```"):
            i += 1
            buf = []
            while i < len(lines) and not lines[i].strip().startswith("```"):
                buf.append(lines[i])
                i += 1
            i += 1
            out.append("<pre><code>" + html.escape("\n".join(buf)) + "</code></pre>")
            continue
        m = re.match(r"^(#{1,6})\s+(.*)$", s)
        if m:
            level, text = len(m.group(1)), m.group(2).strip()
            if level == 1:
                i += 1
                continue
            if level == 2:
                sid = "s%d" % (len(sections) + 1)
                sections.append({"id": sid, "text": text})
                out.append('<h2 id="%s">%s</h2>' % (sid, inline(text)))
            else:
                out.append("<h%d>%s</h%d>" % (level, inline(text), level))
            i += 1
            continue
        if re.match(r"^(-{3,}|\*{3,}|_{3,})$", s):
            out.append("<hr>")
            i += 1
            continue
        if is_table_start(lines, i):
            head = cells(lines[i])
            i += 2
            body = []
            while i < len(lines) and lines[i].lstrip().startswith("|"):
                body.append(cells(lines[i]))
                i += 1
            t = ['<div class="tw"><table><thead><tr>']
            t += ["<th>%s</th>" % inline(c) for c in head]
            t.append("</tr></thead><tbody>")
            for row in body:
                t.append("<tr>" + "".join("<td>%s</td>" % inline(c) for c in row) + "</tr>")
            t.append("</tbody></table></div>")
            out.append("".join(t))
            continue
        if s.startswith(">"):
            buf = []
            while i < len(lines) and lines[i].strip().startswith(">"):
                buf.append(lines[i].strip().lstrip(">").strip())
                i += 1
            out.append("<blockquote><p>%s</p></blockquote>" % inline(" ".join(buf)))
            continue
        if re.match(r"^[-*]\s+", s) or re.match(r"^\d+\.\s+", s):
            ordered = bool(re.match(r"^\d+\.\s+", s))
            items = []
            while i < len(lines):
                cur = lines[i]
                if re.match(r"^\s*([-*]|\d+\.)\s+", cur):
                    items.append(re.sub(r"^\s*([-*]|\d+\.)\s+", "", cur).strip())
                    i += 1
                elif cur.strip() and cur.startswith("  ") and items:
                    items[-1] += " " + cur.strip()
                    i += 1
                elif not cur.strip():
                    nxt = i + 1
                    if nxt < len(lines) and re.match(r"^\s*([-*]|\d+\.)\s+", lines[nxt]):
                        i = nxt
                        continue
                    break
                else:
                    break
            tag = "ol" if ordered else "ul"
            out.append("<%s>%s</%s>" % (tag, "".join("<li>%s</li>" % inline(x) for x in items), tag))
            continue
        buf = []
        while i < len(lines) and lines[i].strip() and not re.match(
                r"^(#{1,6}\s|```|>|\s*[-*]\s|\s*\d+\.\s|-{3,}$)", lines[i].strip()):
            buf.append(lines[i].strip())
            i += 1
        out.append("<p>%s</p>" % inline(" ".join(buf)))
    return "\n".join(out), sections


def count_steps(md):
    nums = [int(n) for n in re.findall(r"^###\s+(\d+)\.", md, re.M)]
    nums += [int(n) for n in re.findall(r"^\*\*(\d+)\.", md, re.M)]
    return max(nums) if nums else 0


# ---------------------------------------------------------------- pages
def svg_markup(path):
    with open(path, encoding="utf-8") as fh:
        s = fh.read()
    s = re.sub(r"<\?xml[^>]*\?>", "", s).strip()
    s = re.sub(r"<!DOCTYPE[^>]*>", "", s, flags=re.I).strip()
    m = re.search(r"<svg[^>]*>", s)
    if not m:
        die("no <svg> element in %s" % path)
    tag = m.group(0)
    w = re.search(r'\swidth="([\d.]+)', tag)
    h = re.search(r'\sheight="([\d.]+)', tag)
    if not (w and h):
        die("%s: the <svg> needs width and height" % path)
    if 'xmlns' not in tag:
        tag_new = tag.replace('<svg', '<svg xmlns="http://www.w3.org/2000/svg"', 1)
    else:
        tag_new = tag
    if 'role=' not in tag_new:
        tag_new = tag_new.replace('<svg', '<svg role="img"', 1)
    s = s.replace(tag, tag_new, 1)
    return s, float(w.group(1)), float(h.group(1))


def page(title, body, extra_head=""):
    return """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>%s</title>
<meta name="color-scheme" content="light">
<link rel="stylesheet" href="assets/style.css">
%s</head>
<body>
%s
</body>
</html>
""" % (html.escape(title), extra_head, body)


def render_index(slices):
    cards = []
    for n, s in enumerate(slices, 1):
        cards.append("""  <a class="card" href="%s.html">
    <span class="card-n">%02d</span>
    <span class="card-body">
      <span class="card-t">%s</span>
      <span class="card-s">%s</span>
      <span class="card-m">%s</span>
    </span>
    <span class="card-go" aria-hidden="true">&rsaquo;</span>
  </a>""" % (s["id"], n, html.escape(s["title"]), html.escape(s.get("subtitle", "")),
             s.get("_meta", "")))
    body = """<header class="top"><div class="wrap">
  <p class="brand">mem0</p>
  <h1>A living map of Marketak</h1>
  <p class="sub">%s</p>
</div></header>
<main class="wrap">
  <p class="kicker">%d slices</p>
  <div class="cards">
%s
  </div>
  <div class="note">
    <p><strong>How this stays alive.</strong> Each slice ships its drawing as an editable Excalidraw
    scene and its walkthrough as text, every step carrying its <code>path:line</code>. The drawing
    can be opened, moved and exported again; the walkthrough is what a person reads. Adding a step
    is an edit in those two files and a rebuild; adding a slice is dropping a folder into
    <code>mem0/slices/</code>.</p>
    <p><a href="%s">README: how to add a step, or a slice</a></p>
  </div>
</main>
<footer class="wrap foot">
  <p>Built from the repository at <a href="%s">ahmed-m-elgammal/delivery</a>. Each page is one slice:
  its drawing, and the walkthrough that numbers it.</p>
</footer>""" % (html.escape(SITE_LEDE), len(slices), "\n".join(cards), README, REPO)
    return page("mem0 · Marketak, drawn as a living map", body)


def render_slice(s):
    svg, w, h = svg_markup(os.path.join(s["dir"], s["drawing"]))
    with open(os.path.join(s["dir"], s["walkthrough"]), encoding="utf-8") as fh:
        md = fh.read()
    body_html, sections = markdown(md)
    steps = s.get("steps") or count_steps(md)
    chips = "".join('<a class="chip" href="#%s">%s</a>' % (x["id"], html.escape(short(x["text"])))
                    for x in sections)
    meta = "%s steps" % steps if steps else "%d sections" % len(sections)
    if steps:
        meta += " &middot; %d sections" % len(sections)
    body = """<header class="top"><div class="wrap">
  <a class="back" href="./">&larr; mem0</a>
  <h1>%s</h1>
  <p class="sub">%s</p>
  <p class="meta">%s &middot; drawing %d &times; %d &middot; <a href="%s.svg">the drawing on its own</a></p>
</div></header>

<nav class="chips" aria-label="Jump to a section"><div class="wrap"><div class="chips-in">
  <span class="chips-l">Sections</span>%s<a class="chip chip-end" href="#text">The text &darr;</a>
</div></div></nav>

<div class="viewer" data-viewer data-w="%d" data-h="%d">
  <div class="vp"><div class="stage" style="width:%dpx;height:%dpx">%s</div></div>
  <div class="ctl">
    <button type="button" data-act="out" aria-label="Zoom out">&minus;</button>
    <span class="pct" aria-live="polite">100%%</span>
    <button type="button" data-act="in" aria-label="Zoom in">+</button>
    <button type="button" data-act="fit" class="fit">Fit width</button>
    <span class="hint">drag to move &middot; pinch to zoom</span>
  </div>
%s
</div>

<main class="wrap md" id="text">
%s
</main>
<footer class="wrap foot">
  <p>Generated from <code>%s</code> in <code>mem0/slices/%s/</code>. The numbers here are the numbers
  on the drawing. <a href="./">All slices</a> &middot; <a href="%s">how to edit this map</a></p>
</footer>
<script src="assets/viewer.js" defer></script>""" % (
        html.escape(s["title"]), html.escape(s.get("subtitle", "")), meta, int(w), int(h),
        s["id"], chips, int(w), int(h), int(w), int(h), svg, scene_line(s), body_html,
        html.escape(s["walkthrough"]),
        s["id"], README)
    return page("%s · mem0" % s["title"], body)


def scene_line(s):
    """The drawing's editable source, offered as a download beside it."""
    scene = s.get("scene")
    if not scene:
        return ""
    return ('  <p class="scene">Editable source: <a href="%s" download>%s</a> &middot; open it at '
            '<a href="https://excalidraw.com" rel="noopener">excalidraw.com</a> and move things '
            'yourself. The walkthrough below is the same map in words.</p>' % (scene, scene))


def short(t, n=34):
    t = re.sub(r"\s+", " ", t).strip()
    return t if len(t) <= n else t[:n - 1].rstrip() + "…"


def main():
    run = "--no-build" not in sys.argv
    slices = discover()
    run_builds(slices, run)
    if os.path.isdir(SITE):
        shutil.rmtree(SITE)
    os.makedirs(os.path.join(SITE, "assets"))
    for f in sorted(os.listdir(ASSETS)):
        shutil.copy2(os.path.join(ASSETS, f), os.path.join(SITE, "assets", f))
    for s in slices:
        svg, w, h = svg_markup(os.path.join(s["dir"], s["drawing"]))
        with open(os.path.join(s["dir"], s["walkthrough"]), encoding="utf-8") as fh:
            md = fh.read()
        steps = s.get("steps") or count_steps(md)
        _, sections = markdown(md)
        bits = []
        if steps:
            bits.append("%d steps" % steps)
        bits.append("%d sections" % len(sections))
        bits.append("drawn %d &times; %d" % (int(w), int(h)))
        s["_meta"] = " &middot; ".join(bits)
    for s in slices:
        with open(os.path.join(SITE, s["id"] + ".html"), "w", encoding="utf-8") as fh:
            fh.write(render_slice(s))
        shutil.copy2(os.path.join(s["dir"], s["drawing"]), os.path.join(SITE, s["id"] + ".svg"))
        if s.get("scene"):
            shutil.copy2(os.path.join(s["dir"], s["scene"]),
                         os.path.join(SITE, s["id"] + ".excalidraw"))
        print("page  %-16s %s.html" % (s["id"], s["id"]))
    with open(os.path.join(SITE, "index.html"), "w", encoding="utf-8") as fh:
        fh.write(render_index(slices))
    print("site  %s  (%d slices)" % (SITE, len(slices)))


if __name__ == "__main__":
    main()
