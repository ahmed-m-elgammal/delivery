# Render harness

A frame proves layout, never behaviour. This is the small thing that lets a
test assert what a reader would see, without a browser, without a testing
library and without a new package.

Four pieces, all under `tests/harness/`:

| File | What it does |
| --- | --- |
| `register.mjs` | Teaches `node --test` to import the app's `.tsx`. TypeScript is already a dev dependency, so its own transpiler does the JSX; the same hook resolves the `@/` alias and answers CSS-module imports with class names. |
| `render.ts` | `renderScreen(element, locale)` renders the real component with the real dictionaries and returns the visible text. `textOf(html)` is the markup-to-words step on its own. |
| `stub-repository.ts` | `stubReads(...answers)` is a repository a test controls: it answers in the order queued, a queued `Error` is thrown instead, and `calls` counts the asks. That is how a screen is made to fail its second read and nothing else. |
| `store.ts` | `createStore(initial)` is a value, its readers, and a way to change it. A screen that keeps its state here can be rendered, transitioned and rendered again. |

## Use it

    import './harness/register.mjs';               // first, before any component

    const { renderScreen } = await import('./harness/render.ts');
    const { SettlementsView } = await import(
      '../src/features/admin-settlements/presentation/components/SettlementsView.tsx'
    );

    const text = renderScreen(createElement(SettlementsView, { state }), 'en');
    assert.match(text, /485 EGP/);

The dynamic `import()` is deliberate: the hook has to be registered before a
component module is loaded.

## Give a screen a transition test

A view that takes its state as a prop can already be asserted, in both
languages, for any state a test can write down. The part that needs a store is
the step between two states:

1. Keep the screen's state in `createStore`, beside the rule that changes it.
2. Have the hook read it with `useSyncExternalStore` instead of `useState`, so
   the browser and the test see the same state object.
3. In the test, drive the change with `store.set(...)` and render again. The
   assertion is then about the words on the screen, not about a return value.

`tests/renderHarness.test.ts` proves all of this on two real screens and on one
driven transition.

## Limits, stated plainly

- Effects do not run in a server render, so a screen whose loading still lives
  in `useEffect` can be asserted at any given state but not transitioned. That
  is what the store is for.
- There are no clicks. A test drives state, not the DOM.
- A component that needs the Next router will need its own stub; nothing here
  provides one.
