# The rider, and the platform under it

43 steps: identity, the shift, the open pool, the claim, the shop, the road, the door, and the money
that runs through every one of them, plus the platform services that hold it all up.

## Where the drawing comes from now

The drawing on the site is **`rider-platform.svg`**, rendered from **`rider-platform.excalidraw`**
(Excalidraw → Export image → SVG). The scene is the source of truth: open it at excalidraw.com, move
what you like, export the SVG again over `rider-platform.svg`, and the next build publishes it.

`map-rider-platform.json` + `render-map.mjs` are still here and still run (`node render-map.mjs`):
they produce `map-rider-platform.svg`, the older engine's layout of the same rows, which is no longer
on the site. The walkthrough, `walkthrough.md`, is kept by hand; a new step means a row in the JSON
for the engine, a box in the scene, and a numbered entry in the walkthrough.

    node render-map.mjs       # rewrites map-rider-platform.svg (the engine's own layout)
    python3 ../../build.py    # rebuilds the site
