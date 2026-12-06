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

## The extractor is not deterministic, measured 2026-12-06

Same worker code, same two fixture photos (`test/fixtures/real/opa-page1.jpg`,
`opa-page2.jpg`), same model (`@cf/mistralai/mistral-small-3.1-24b-instruct`),
`temperature: 0` and `max_tokens: 4096` in every call, and `partial false` in every
reply. Three strict price gate runs, and two of them agree to the row:

| run | head | page 1 | gate |
| --- | --- | --- | --- |
| 47649883261 | 49e5639 | `passes 1:25`, rows 22, exact 17, missing 1, untagged 0 | pass |
| 47654157236 | f50b5eb0 | `passes 1:25`, rows 22, exact 17, missing 1, untagged 0 | pass |
| 47654849357 | 042b9c6 | `passes 1:28`, rows 23, exact 13, missing 7, untagged 1 | fail |

The failing read: `وجبه فاهيتا` is printed at 160, the model showed 170 on
`وحيه فاهيتا` and did not tag it. That read also lost six more printed items than
the other two (7 missing against 1).

It is not the branch. `git diff --stat f50b5eb0 042b9c6 -- workers/` is one line, a
comment in `workers/menu-photos/src/budget.ts` naming the migration file, and the
same one line is the whole diff from 49e5639. The three commits on top add a
reservation before the model call and a usage read after it; a refusal is a 429
before any model call, and the failing run's log has no 429, no quota line and no
refusal in the extraction step.

Page 2 barely moved in any of the three: 23 rows, exact 19, three wrong and tagged,
one known wrong, nothing untagged.

What this means, and what it does not:

- The gate is a sample, not a certificate. A green run says one read of these two
  photos was clean, not that the reader is stable. `--strict` failing on the third
  run is the gate doing its job.
- A retry after a red is not evidence. Two greens and one red on identical code is
  the same fact whichever way the retry lands, and a green on a retry reads as "the
  gate passes".
- The design already assumes this: a vendor confirms prices before anything goes
  live. This is the measured example behind that assumption.
- Not measured: whether a second pass over the same page, compared with the first,
  would catch this. It would separate drift from a real change, at one more model
  call per page.
