# -*- coding: utf-8 -*-
"""Generate the portrait SVG diagram and the numbered walkthrough from journey_data."""
import html
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from journey_data import PHASES, STEPS, ARABIC

# Numbers follow list order, so a step can be inserted without renumbering by hand.
for _i, _s in enumerate(STEPS, 1):
    _s["n"] = _i

# ---------------------------------------------------------------- geometry
W = 990
M = 16
LANES = {
    "customer": dict(label="CUSTOMER", x=16, w=146, fill="#E9F1FE", stroke="#1F5FBF", ink="#123A75"),
    "app":      dict(label="APP (phone)", x=174, w=190, fill="#E8F6EC", stroke="#1F7A3F", ink="#12512A"),
    "db":       dict(label="DATABASE (Supabase)", x=376, w=286, fill="#FFF4E3", stroke="#A35C00", ink="#6B3D00"),
    "vendor":   dict(label="VENDOR", x=674, w=142, fill="#F2ECFF", stroke="#5B3FA8", ink="#3B2870"),
    "rider":    dict(label="RIDER", x=828, w=146, fill="#FFECEF", stroke="#A8324A", ink="#7A2233"),
}
GAP = 14
TITLE_FS = 15.5
CALL_FS = 10.5
REF_FS = 9.5
LH_T = 17.0
LH_C = 13.0
LH_R = 11.5
PAD = 8.0
NUM_W = 26.0

FONT = "'Helvetica Neue', Helvetica, Arial, 'Noto Sans', sans-serif"
MONO = "'SF Mono', 'DejaVu Sans Mono', Menlo, Consolas, monospace"
ARABIC_FONT = "'Noto Sans Arabic', 'Noto Naskh Arabic', 'Geeza Pro', sans-serif"


def esc(s):
    return html.escape(s, quote=True)


def wrap(text, width, fs, mono=False):
    """Greedy wrap by estimated character width, breaking tokens that do not fit."""
    cw = fs * (0.62 if mono else 0.50)
    maxchars = max(6, int(width / cw))
    lines, cur = [], ""
    for word in text.split(" "):
        while len(word) > maxchars:
            room = maxchars - (len(cur) + 1 if cur else 0)
            if room < 8:
                lines.append(cur)
                cur = ""
                room = maxchars
            # prefer breaking after a dot, an underscore, a slash or a bracket
            cut = room
            for i in range(min(room, len(word)) - 1, 7, -1):
                if word[i] in "._/(":
                    cut = i + 1
                    break
            if cur:
                cur += " " + word[:cut]
            else:
                cur = word[:cut]
            lines.append(cur)
            cur = ""
            word = word[cut:]
        cand = (cur + " " + word).strip()
        if len(cand) <= maxchars or not cur:
            cur = cand
        else:
            lines.append(cur)
            cur = word
    if cur:
        lines.append(cur)
    return lines


def short_ref(ref):
    """The diagram keeps a ref short; the walkthrough carries the full path.

    Migrations are cited the way the repo itself cites them, by number and line
    (0166:306-315 means supabase/migrations/0166_*.sql, lines 306-315).
    """
    ref = re.sub(r"supabase/migrations/(\d{4})_[a-z0-9_]+\.sql:(\d+(?:-\d+)?)",
                 r"\1:\2", ref)
    ref = re.sub(r"supabase/migrations/(\d{4})_[a-z0-9_]+\.sql", r"\1", ref)
    out = []
    for part in [r.strip() for r in re.split(r"[;,]", ref) if r.strip()]:
        p2 = part.replace("app/lib/", "app/")
        if p2.startswith("packages/"):
            bits = p2.split("/")
            p2 = bits[1] + "/" + bits[-1]
        out.append(p2)
    return ", ".join(out)


def card(s, y):
    lane = LANES[s["lane"]]
    x = lane["x"] + 6
    w = lane["w"] - 12
    inner = w - PAD * 2
    title_lines = wrap(s["title"], inner - NUM_W, TITLE_FS)
    call_lines = wrap(s["call"], inner, CALL_FS, mono=True)
    ref_lines = wrap(short_ref(s["ref"]), inner, REF_FS, mono=True)
    h = (PAD + 16 + LH_T * len(title_lines) + 4
         + LH_C * len(call_lines) + 3 + LH_R * len(ref_lines) + PAD + 3)
    return dict(x=x, y=y, w=w, h=h, cx=x + w / 2.0,
                title=title_lines, call=call_lines, ref=ref_lines,
                lane=lane, kind=s["kind"])


def render_card(s, c):
    lane, out = c["lane"], []
    x, y, w, h = c["x"], c["y"], c["w"], c["h"]
    decision = c["kind"] == "decision"
    terminal = c["kind"] == "terminal"
    fill = "#FFFFFF" if decision else lane["fill"]
    stroke = "#B8860B" if decision else ("#444444" if terminal else lane["stroke"])
    dash = ' stroke-dasharray="5 4"' if terminal else ""
    rx = 3 if decision else 8
    out.append(f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" rx="{rx}" '
               f'fill="{fill}" stroke="{stroke}" stroke-width="{1.6 if decision else 1.1}"{dash}/>')
    # number chip
    chip_fill = "#B8860B" if decision else lane["stroke"]
    if terminal:
        chip_fill = "#444444"
    out.append(f'<rect x="{x + PAD - 2:.1f}" y="{y + PAD - 2:.1f}" width="22" height="15" rx="7.5" fill="{chip_fill}"/>')
    out.append(f'<text x="{x + PAD + 9:.1f}" y="{y + PAD + 9.4:.1f}" font-family="{FONT}" font-size="10" '
               f'font-weight="700" fill="#FFFFFF" text-anchor="middle">{s["n"]}</text>')
    ty = y + PAD + 11.5
    for line in c["title"]:
        out.append(f'<text x="{x + PAD + NUM_W:.1f}" y="{ty:.1f}" font-family="{FONT}" font-size="{TITLE_FS}" '
                   f'font-weight="700" fill="{lane["ink"]}">{esc(line)}</text>')
        ty += LH_T
    ty += 4
    for line in c["call"]:
        out.append(f'<text x="{x + PAD:.1f}" y="{ty:.1f}" font-family="{MONO}" font-size="{CALL_FS}" '
                   f'fill="#222222">{esc(line)}</text>')
        ty += LH_C
    ty += 3
    for line in c["ref"]:
        out.append(f'<text x="{x + PAD:.1f}" y="{ty:.1f}" font-family="{MONO}" font-size="{REF_FS}" '
                   f'fill="#666666">{esc(line)}</text>')
        ty += LH_R
    return "\n".join(out)


def arrow(x1, y1, x2, y2):
    """Down, across, down. Arrowhead at the end."""
    mid = y1 + 8
    if abs(x1 - x2) < 1.5:
        return (f'<path d="M{x1:.1f},{y1:.1f} L{x1:.1f},{y2 - 1:.1f}" fill="none" stroke="#3A3A3A" '
                f'stroke-width="1.3" marker-end="url(#ah)"/>')
    return (f'<path d="M{x1:.1f},{y1:.1f} L{x1:.1f},{mid:.1f} L{x2:.1f},{mid:.1f} L{x2:.1f},{y2 - 1:.1f}" '
            f'fill="none" stroke="#3A3A3A" stroke-width="1.3" marker-end="url(#ah)"/>')


def build_svg():
    body = []
    y = 0

    # ---------------- header
    y = 0
    body.append(f'<rect x="0" y="0" width="{W}" height="{y}" fill="#FFFFFF"/>')
    body.append(f'<text x="{M}" y="40" font-family="{FONT}" font-size="26" font-weight="800" fill="#111111">'
                f'Marketak · the customer&#8217;s side, end to end</text>')
    body.append(f'<text x="{M}" y="63" font-family="{FONT}" font-size="13" fill="#444444">'
                f'Every step names the call it makes and the rule that decides what happens next. '
                f'The numbers match the numbered walkthrough.</text>')
    body.append(f'<text x="{M}" y="81" font-family="{MONO}" font-size="11" fill="#666666">'
                f'Code at main 79efd659, 25 Dec 2026 · NNNN:lines = supabase/migrations/NNNN_*.sql · '
                f'pkg/file.dart:NN = a line in that file</text>')

    # legend
    lx, ly = M, 96
    body.append(f'<text x="{lx}" y="{ly + 12}" font-family="{FONT}" font-size="11" font-weight="700" '
                f'fill="#333333">LANES</text>')
    lx += 52
    for key, lane in LANES.items():
        body.append(f'<rect x="{lx}" y="{ly}" width="14" height="14" rx="3" fill="{lane["fill"]}" '
                    f'stroke="{lane["stroke"]}" stroke-width="1.1"/>')
        body.append(f'<text x="{lx + 19}" y="{ly + 11}" font-family="{FONT}" font-size="10.5" '
                    f'fill="#333333">{esc(lane["label"])}</text>')
        lx += 34 + len(lane["label"]) * 6.2
    body.append(f'<rect x="{lx}" y="{ly}" width="14" height="14" rx="3" fill="#FFFFFF" stroke="#B8860B" '
                f'stroke-width="1.6"/>')
    body.append(f'<text x="{lx + 19}" y="{ly + 11}" font-family="{FONT}" font-size="10.5" fill="#333333">'
                f'a decision</text>')
    lx += 92
    body.append(f'<rect x="{lx}" y="{ly}" width="14" height="14" rx="3" fill="#FFFFFF" stroke="#444444" '
                f'stroke-width="1.1" stroke-dasharray="4 3"/>')
    body.append(f'<text x="{lx + 19}" y="{ly + 11}" font-family="{FONT}" font-size="10.5" fill="#333333">'
                f'what does not exist</text>')
    body.append(f'<text x="{M}" y="{ly + 30}" font-family="{FONT}" font-size="10.5" fill="#666666">'
                f'Read at fit-width for the shape of the journey; pinch to zoom for each call and rule. '
                f'The Arabic the customer actually reads is collected at the foot of the page.</text>')

    y = 146

    # ---------------- phases and steps
    cards = {}
    by_phase = {}
    for s in STEPS:
        by_phase.setdefault(s["phase"], []).append(s)

    prev = None
    for pid, pname in PHASES:
        first = by_phase[pid][0]
        target_cx = LANES[first["lane"]]["x"] + LANES[first["lane"]]["w"] / 2.0
        if prev is not None:
            body.append(arrow(prev["cx"], prev["y"] + prev["h"], target_cx, y - 2))
        # phase bar
        body.append(f'<rect x="{M}" y="{y}" width="{W - 2 * M}" height="26" rx="4" fill="#1B1B1B"/>')
        body.append(f'<text x="{M + 10}" y="{y + 18}" font-family="{FONT}" font-size="13" font-weight="800" '
                    f'fill="#FFFFFF">{pid} · {esc(pname)}</text>')
        y += 32
        # lane labels
        for key, lane in LANES.items():
            body.append(f'<text x="{lane["x"] + 4}" y="{y + 9}" font-family="{FONT}" font-size="8.5" '
                        f'font-weight="700" letter-spacing="0.6" fill="#8A8A8A">{esc(lane["label"].upper())}</text>')
        body.append(f'<line x1="{M}" y1="{y + 13}" x2="{W - M}" y2="{y + 13}" stroke="#DDDDDD" stroke-width="1"/>')
        rule_y = y + 13
        y += 22
        first_in_phase = True
        for st in by_phase[pid]:
            c = card(st, y)
            cards[st["n"]] = c
            body.append(render_card(st, c))
            if first_in_phase:
                body.append(arrow(c["cx"], rule_y + 2, c["cx"], c["y"] - 1))
                first_in_phase = False
            else:
                body.append(arrow(prev["cx"], prev["y"] + prev["h"], c["cx"], c["y"]))
            prev = c
            y += c["h"] + GAP
        y += 10

    # ---------------- appendix: what the customer reads
    y += 14
    body.append(f'<rect x="{M}" y="{y}" width="{W - 2 * M}" height="26" rx="4" fill="#7A2233"/>')
    body.append(f'<text x="{M + 10}" y="{y + 18}" font-family="{FONT}" font-size="13" font-weight="800" '
                f'fill="#FFFFFF">WHAT THE CUSTOMER ACTUALLY READS (the app&#8217;s own Arabic)</text>')
    y += 34
    col1 = 300
    for code, ar, ref in ARABIC:
        row_h = 34
        body.append(f'<rect x="{M}" y="{y}" width="{W - 2 * M}" height="{row_h}" fill="#FAFAFA" '
                    f'stroke="#E6E6E6" stroke-width="0.7"/>')
        body.append(f'<text x="{M + 8}" y="{y + 13}" font-family="{MONO}" font-size="9.5" fill="#222222">'
                    f'{esc(code)}</text>')
        body.append(f'<text x="{M + 8}" y="{y + 26}" font-family="{MONO}" font-size="8" fill="#888888">'
                    f'{esc(ref)}</text>')
        body.append(f'<text x="{W - M - 8}" y="{y + 21}" font-family="{ARABIC_FONT}" font-size="13" '
                    f'fill="#111111" text-anchor="start" direction="rtl">{esc(ar)}</text>')
        y += row_h
    y += 24

    body.append(f'<text x="{M}" y="{y}" font-family="{FONT}" font-size="10" fill="#777777">'
                f'Drawn from the repository at main; nothing here is a rule the code does not contain. '
                f'Where a rule is missing (a minimum order, a phone sign-in, an order chat) the drawing says so '
                f'instead of inventing one.</text>')
    y += 30

    svg = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{y}" viewBox="0 0 {W} {y}" '
           f'font-family="{FONT}">',
           '<title>Marketak: the customer&#8217;s side, end to end</title>',
           '<desc>One portrait page, a lane per actor (customer, app, database, vendor, rider), '
           '70 numbered steps, each naming the call it makes and the rule with file and line.</desc>',
           '<defs><marker id="ah" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="6" markerHeight="6" '
           'orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="#3A3A3A"/></marker></defs>',
           f'<rect x="0" y="0" width="{W}" height="{y}" fill="#FFFFFF"/>']
    svg += body
    svg.append('</svg>')
    return "\n".join(svg), y


def build_md():
    out = []
    out.append("# Marketak: the customer's side, end to end")
    out.append("")
    out.append("A numbered walkthrough of every step a customer's journey goes through in the app, "
               "what call it makes, and the rule that decides what happens next.")
    out.append("")
    out.append("Grounded in the repository at `main`, commit `79efd659` (25 Dec 2026). "
               "Citations are `path:line` inside the repo; `supabase/migrations/NNNN_*.sql:NN` is a line in that "
               "migration, which is the current definition of the function it names unless a later migration "
               "redefines it (each entry names the latest one).")
    out.append("")
    out.append("Numbers match the diagram (`marketak-customer-journey.svg`). "
               "The diagram is one portrait page with a lane per actor: customer, app, database, vendor, rider.")
    out.append("")
    out.append("Three things this document says plainly because the code says them plainly:")
    out.append("")
    out.append("- **There is no phone-number sign-in.** Sign-in is Google or Apple; the phone number is "
               "collected at the profile gate before the first order.")
    out.append("- **There is no minimum order.** No column, no setting, no check. The smallest order the "
               "server accepts is one line of quantity 1.")
    out.append("- **There is no order chat.** No table, no screen, no function. It is planned, not built.")
    out.append("")
    for pid, pname in PHASES:
        out.append(f"## {pid}. {pname[0] + pname[1:].lower()}")
        out.append("")
        for s in [x for x in STEPS if x["phase"] == pid]:
            out.append(f"### {s['n']}. {s['title']}")
            out.append("")
            out.append(f"**Who:** {s['who']}")
            out.append("")
            out.append(f"**What happens:** {s['what']}")
            out.append("")
            out.append(f"**Call:** `{s['call']}` — {s['ref']}")
            out.append("")
            out.append(f"**Rule:** {s['rule']}")
            out.append("")
    out.append("## What the customer actually reads (the app's Arabic)")
    out.append("")
    out.append("| code the server sends | what the customer sees | where |")
    out.append("| --- | --- | --- |")
    for code, ar, ref in ARABIC:
        out.append(f"| `{code}` | {ar} | `{ref}` |")
    out.append("")
    out.append("The app maps the server's code to this text (`packages/cart/lib/src/presentation/"
               "checkout_failure_text.dart:15-59`); it never prints the server's prose, and an unknown code "
               "falls back to the generic line (`cart_localizations_ar.dart:94`).")
    out.append("")
    return "\n".join(out)




def build_html():
    """A print-friendly copy of the walkthrough, for reading on a phone."""
    parts = ["""<!doctype html><html lang="en"><head><meta charset="utf-8">
<title>Marketak: the customer's side, end to end</title>
<style>
 @page { size: A4; margin: 16mm 14mm; }
 body { font-family: -apple-system, 'Helvetica Neue', Arial, 'Noto Sans', sans-serif;
        font-size: 10.5pt; line-height: 1.45; color: #111; }
 h1 { font-size: 20pt; margin: 0 0 4pt; }
 h2 { font-size: 13pt; margin: 16pt 0 6pt; padding: 4pt 6pt; background: #1b1b1b; color: #fff;
      border-radius: 3pt; page-break-after: avoid; }
 h3 { font-size: 11.5pt; margin: 11pt 0 3pt; page-break-after: avoid; }
 p { margin: 3pt 0; }
 .k { font-weight: 700; }
 code, .mono { font-family: 'SF Mono', 'DejaVu Sans Mono', Menlo, monospace; font-size: 9pt; }
 .ref { color: #666; font-size: 8.5pt; }
 .ar { font-family: 'Noto Sans Arabic', 'Geeza Pro', sans-serif; direction: rtl; text-align: right;
       font-size: 11pt; }
 table { width: 100%; border-collapse: collapse; margin-top: 6pt; }
 th, td { border-bottom: 0.5pt solid #ddd; padding: 3pt 4pt; vertical-align: top; text-align: left; }
 th { font-size: 9pt; color: #444; }
 .lead { color: #333; }
 .note { background: #f6f6f6; border-left: 3pt solid #999; padding: 6pt 8pt; margin: 8pt 0; }
</style></head><body>"""]
    parts.append("<h1>Marketak: the customer's side, end to end</h1>")
    parts.append("<p class='lead'>A numbered walkthrough of every step a customer's journey goes through in the "
                 "app, what call it makes, and the rule that decides what happens next.</p>")
    parts.append("<p class='ref'>Grounded in the repository at <code>main</code>, commit <code>79efd659</code> "
                 "(25 Dec 2026). Citations are <code>path:line</code> inside the repo. "
                 "Numbers match the diagram.</p>")
    parts.append("<div class='note'><span class='k'>Three things the code says plainly:</span>"
                 "<br>No phone-number sign-in: Google or Apple, and the phone is collected at the profile gate."
                 "<br>No minimum order: no column, no setting, no check."
                 "<br>No order chat: no table, no screen, no function.</div>")
    for pid, pname in PHASES:
        parts.append(f"<h2>{pid}. {pname[0] + pname[1:].lower()}</h2>")
        for s in [x for x in STEPS if x["phase"] == pid]:
            parts.append(f"<h3>{s['n']}. {html.escape(s['title'])}</h3>")
            parts.append(f"<p><span class='k'>Who:</span> {html.escape(s['who'])}</p>")
            parts.append(f"<p><span class='k'>What happens:</span> {html.escape(s['what'])}</p>")
            parts.append(f"<p><span class='k'>Call:</span> <code>{html.escape(s['call'])}</code> "
                         f"<span class='ref'>— {html.escape(s['ref'])}</span></p>")
            parts.append(f"<p><span class='k'>Rule:</span> {html.escape(s['rule'])}</p>")
    parts.append("<h2>What the customer actually reads (the app's Arabic)</h2>")
    parts.append("<table><tr><th>code the server sends</th><th>what the customer sees</th>"
                 "<th>where</th></tr>")
    for code, ar, ref in ARABIC:
        parts.append(f"<tr><td class='mono'>{html.escape(code)}</td><td class='ar'>{html.escape(ar)}</td>"
                     f"<td class='ref mono'>{html.escape(ref)}</td></tr>")
    parts.append("</table>")
    parts.append("<p class='ref'>The app maps the server's code to this text "
                 "(<code>packages/cart/lib/src/presentation/checkout_failure_text.dart:15-59</code>); "
                 "it never prints the server's prose.</p>")
    parts.append("</body></html>")
    return "\n".join(parts)


if __name__ == "__main__":
    svg, height = build_svg()
    open(os.path.join(HERE, "customer-journey.svg"), "w").write(svg)
    md = build_md()
    open(os.path.join(HERE, "walkthrough.md"), "w").write(md)
    if os.environ.get("MEM0_PRINT_HTML") == "1":
        open(os.path.join(HERE, "walkthrough-print.html"), "w").write(build_html())
    print("svg height", height, "steps", len(STEPS), "md lines", md.count("\n"))
