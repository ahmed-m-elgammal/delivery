# Evidence boundaries, 2026-12-06

- `prove.mjs` compares against `web/tests/fixtures/menus/plainmenu.csv`, the
  expected data used to render the synthetic fixture image. This is independent
  expected data, not row-internal OCR consistency. It is a synthetic-fixture
  check, not the human-read real-photo check.
- `photo-report.mjs --truth` checks real OPA photos against human-read
  `opa-truth.json`. Its result must stay separate from the synthetic check.
- Cancelled measurement run 47624169645 started at 07:42:24 UTC and was cancelled
  around 07:48 UTC, about six minutes, not two hours. Its extraction completed
  in 12.1 seconds. The record does not diagnose a hung query. Query abort and
  step timeout are preventative bounds.
- Both `/extract` and `/translate` use mistral-small-3.1-24b. The workflow's
  llama-3.2-11b calls request licence acceptance. Its neuron total is not a
  photo-extraction price.
- Delayed cumulative account totals do not establish which calls they include.
  Do not divide those totals by local log counts to infer route or menu cost.
- The allowance is two exact, hand-written name pairs. Pre-existing matching
  also removes whitespace, checks prefixes and allows up to two edits. That
  fallback was moved without changing its rule; it is not part of the new
  allowance. Prices are compared unchanged after pairing; each printed row can
  be claimed once. Recognizing the previously unmatched water names increases
  the matched numerator, but cannot add a printed row or double-count it.
- Old workflow reruns 47522278139 and 47522888639 overlapped and returned 401s
  after another run changed the shared preview secret. These are contaminated
  executions, not code-caused reds. The overlapping green 47522286148 is not
  clean validation either. Current serialized revision needs its own clean run.
