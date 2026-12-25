# mem0

A living map of Marketak: one page per slice of the system, every step naming the call it makes and
the rule that decides it. The customer's side, the vendor and the admin, the rider and the platform
under them.

It is built, not drawn. Each slice is a **data file** (the steps, their lanes, their calls) plus a
**layout script** that turns that data into an SVG and a numbered walkthrough. The next thing we
build is a row in a data file, and the picture recomputes itself. Nothing on these pages is placed
by hand, so nothing goes stale silently: a step that changes is a line that changes.

The site is plain static files. No framework, no build at page load. GitHub Pages serves it as it is.

## What is here

```
mem0/
  README.md                  this file
  build.py                   the site builder: runs each slice, then writes site/
  assets/style.css           the site's one stylesheet
  assets/viewer.js           drag to pan, pinch to zoom (no dependencies)
  slices/
    customer/                slice.json, customer.svg + customer.excalidraw, journey_data.py, gen.py, walkthrough.md
    vendor-admin/            slice.json, vendor-admin.svg + vendor-admin.excalidraw, content_vendor_admin.py, diagram_lib.py, build.py, walkthrough.md
    rider-platform/          slice.json, rider-platform.svg + rider-platform.excalidraw, map-rider-platform.json, render-map.mjs, walkthrough.md
  site/                      generated. Not committed. Pages deploys what the workflow builds.
```

Each slice keeps its own engine on purpose: the three drawings are laid out differently, and one
engine for all three would have been a worse picture for each. What they share is the contract
below, not the code.

**Where a drawing comes from.** Each slice has two drawing files: `<slice>.excalidraw`, the editable
scene, and `<slice>.svg`, its render (Excalidraw → Export image → SVG). The scene is the source of
truth for the picture; edit it, export over the SVG, rebuild. The walkthrough stays text, and it is
where every rule and `path:line` citation lives. Each slice's own README says which file is which.
The older generators still live in the slice folders and still run; they keep the walkthrough in
step with the data, and they still produce their own engine drawings, which the site no longer
shows.

## Build it

    python3 mem0/build.py              # every slice's build, then the site into mem0/site/
    python3 mem0/build.py --no-build   # only re-render the site from what is already on disk

Needs `python3` and `node`, nothing installed. Open `mem0/site/index.html` to look at it, or serve
the folder with any static server.

## Add a step

A step is data, in the slice it belongs to. Open that slice's data file, add the row, and re-run
its build:

| slice | edit | then |
| --- | --- | --- |
| customer | `slices/customer/journey_data.py`: add to `STEPS` | `python3 mem0/build.py` |
| vendor and admin | `slices/vendor-admin/content_vendor_admin.py`: a `Node` in a row of its panel | `python3 mem0/build.py` |
| rider and platform | `slices/rider-platform/map-rider-platform.json`: a row in `steps` | `python3 mem0/build.py` |

Numbers follow list order in the customer slice, so a new step does not renumber the others by
hand. In the other two, give the step the next number and add the same number to `walkthrough.md`
with its call and its `path:line`. Each slice's own README says exactly what its rows look like.

A step that changes a rule is two edits: the row, and the sentence in `walkthrough.md` that cites
the migration. The drawing follows the row; the walkthrough is the part a person reads.

## Add a slice

1. Make `mem0/slices/<name>/` and put in it: the data file, its layout script, and a
   `walkthrough.md` that numbers the same steps.
2. Write `slice.json` beside them:

       {
         "id": "<name>",
         "order": 4,
         "title": "The money, end to end",
         "subtitle": "One line under the title on the page and on the index.",
         "build": ["python3", "gen.py"],
         "drawing": "money.svg",
         "scene": "money.excalidraw",
         "walkthrough": "walkthrough.md",
         "steps": 31
       }

   `build` is optional (a slice whose walkthrough and drawing are already committed can leave it
   out); it runs in the slice's own folder. `drawing` is the SVG the page shows, and `scene` is the
   `.excalidraw` it was rendered from, offered as a download on the page.
3. Run `python3 mem0/build.py`. The slice gets a page, a card on the index, and its drawing is
   inlined so it can be zoomed. Nothing else is edited: `build.py` discovers slices by looking for
   `slice.json`.

## The site

- `index.html` lists the slices, each with its step count and drawing size.
- `<slice>.html` is one slice: the drawing inline (drag to pan, pinch or wheel to zoom, double-tap to
  jump in, `Fit width` to reset), a sticky section bar that jumps into the walkthrough, and the
  walkthrough as text underneath.
- `<slice>.svg` is the drawing on its own, and `<slice>.excalidraw` is its editable source, offered
  on the page as a download so it can be opened at excalidraw.com.

The drawings are very tall and narrow (the customer's is 990 × 12,174), which is why they are inline
SVG on a page with its own pan and zoom rather than an image in a document.

## Deploy

`.github/workflows/mem0-pages.yml` builds the site and publishes it to GitHub Pages on every push
to `main` that touches `mem0/`, plus by hand from the Actions tab. It touches nothing else: no app
build, no migration, no other workflow.

The workflow enables Pages on its first run (`configure-pages` with `enablement: true`). If the
repository ever turns Pages off, turn it back on in Settings → Pages → Source: **GitHub Actions**.

## Rules

- The repository is public. Everything in `mem0/` is public the moment it is pushed.
- Nothing here writes to the app, its database or its CI. It reads the repository and draws it.
- Every claim in a walkthrough carries a `path:line`. If the code moves, the line is the thing to
  fix, and the diagram will still be right about the shape.
