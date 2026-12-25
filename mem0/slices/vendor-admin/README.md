# The vendor and admin map (mem0)

A living map of the part of Marketak that runs without the customer. It is built from a data
file by a layout script, so the next thing we build is a new row, not a redraw.

## The three files that matter

| File | What it is | Do you edit it? |
| --- | --- | --- |
| `content_vendor_admin.py` | the source: title, lanes, every step (number, lane, title, call, note), every edge, the state table at the top | **yes, this is the one** |
| `diagram_lib.py` | the layout engine: lanes, row heights, boxes, diamonds, arrows, text wrapping, colours | only to change how it looks |
| `build.py` | runs the engine on the content file and writes the SVG, then the PNG | no |

Outputs: `vendor_admin-flow.svg` and `vendor_admin-flow.png` (2x, so a phone can pinch in).

    python3 build.py                       # content_vendor_admin.py -> svg + png
    python3 build.py content_money.py      # a second slice through the same engine

## Adding a step

1. In `content_vendor_admin.py`, add a node to the panel it belongs to:

       ('v45', 'vendor', 45, 'Set the item weight', 'set_item_weight', 'the price follows the grams'),

   The tuple is `(id, lane, number, title, call, note)`. `lane` is one of
   `customer`, `vendor`, `rider`, `admin`, `money`; a `system` actor is a colour, not a lane.
   For a decision use `Node(..., kind='decision')` instead of a tuple, and give it no number if it
   is not a numbered step in the walkthrough.
2. Put the node in a row of the panel: a row is a dict of lane to node, and a lane with no node is
   simply left out. Rows are laid out top to bottom; the panel grows by itself.
3. Add an edge: `('v44', 'v45', 'label', 'auto')`. The fourth value is the routing:
   `auto` (vertical or elbow), `row` (sideways in one row), `offset` (a second exit from a diamond),
   `gutter` / `gutter_r` (a branch that runs down the lane's left or right rail), `dashed`
   (a connection that is not a step), `gutter` for a side branch.
4. Add the same number to `walkthrough.md`, with the call and the rule and its `path:line`.

Nothing else moves. Row heights, arrow routes and the page height are recomputed.

## What the picture assumes

- One **order** holds one **part** per shop. Every status, cancel, refusal and ledger line belongs
  to a part.
- The step table (`status_steps`) decides who may set which step; `apply_order_event` enforces it.
  The top block of the diagram is that table, drawn as a chain.
- Numbers are the walkthrough's numbers. If they drift, the picture and the explanation disagree,
  which is the one failure this format is meant to prevent.

## Where the drawing comes from now

The drawing on the site is **`vendor-admin.svg`**, rendered from **`vendor-admin.excalidraw`**
(Excalidraw → Export image → SVG). The scene is the source of truth: open it at excalidraw.com, move
a box, export the SVG again over `vendor-admin.svg`, and the next build publishes it.

The files above still do their job. `content_vendor_admin.py` + `diagram_lib.py` + `build.py` still
run (`python3 build.py`) and still produce `vendor_admin-flow.svg` and its PNG: the older engine's
layout of the same panels, no longer on the site. The walkthrough, `walkthrough.md`, is kept by hand,
and it is where the calls and the `path:line` citations live.

So a new step is three edits: a node in `content_vendor_admin.py` (the engine's picture), a box in
`vendor-admin.excalidraw` (the picture on the site), and a numbered entry in `walkthrough.md`.
