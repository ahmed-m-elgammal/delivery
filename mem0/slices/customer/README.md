# The customer's side

74 steps, from the icon tap to the door: sign in, the address, browsing, the cart, checkout, the
order's life, and every place it stops short.

## Where the drawing comes from now

The drawing on the site is **`customer.svg`**, rendered from **`customer.excalidraw`** (Excalidraw →
Export image → SVG). The scene is the source of truth: open `customer.excalidraw` at
excalidraw.com, move a box, export the SVG again over `customer.svg`, and the page picks it up on
the next build. Nothing in the site has to change.

`journey_data.py` + `gen.py` are still here and still run: they regenerate **`walkthrough.md`**, the
numbered text under the drawing, which is where the rules and the `path:line` citations live. `gen.py`
also writes `customer-journey.svg`, the older engine's layout of the same data; it is no longer on
the site, and it is the reason the walkthrough and the numbers stay in step.

So: a new step is a row in `journey_data.py` (the walkthrough follows), and a moved box is an edit in
`customer.excalidraw` (the picture follows). They are two files on purpose; the numbers are the
contract between them.

    python3 gen.py            # rewrites walkthrough.md and customer-journey.svg
    python3 ../../build.py    # rebuilds the site
