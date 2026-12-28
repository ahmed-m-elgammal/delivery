# Map: two known limits we are leaving on purpose

29 December 2026. Decided by Ali.

The map work in #887 fixes the shop icons, the opening view and how many pins get drawn. Two things are deliberately left as they are, because they only bite at a scale we do not have yet. In Ali's words: "we will have like 300-400 vendors later, we will work on this part".

## 1. Shop names are still worked out for every shop, every frame

The icons are now only built when they can be seen. But the label pass still measures a text layout for every pinned shop on every camera movement. At 16 vendors nobody notices. At 300-400 it will drag.

Plan: remember the measured names instead of re-measuring them, and only measure the ones near the visible area.

## 2. The opening view has no floor on how far it zooms out

The opening now fits every pinned shop, which is what makes two shops 13 km apart open together instead of on the empty ground between them. There is no lower bound, so if vendors are ever spread across a whole governorate the map opens so wide that the pins are single pixels and the names cannot be read.

Plan: a floor around zoom 11-12 on the opening fit. It keeps the fix and caps the downside.

Both are small. Neither is a bug in what shipped.
