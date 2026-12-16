# What we learned about the build, and where it bit us

Things learned the hard way while building Marketak that are not in the code: a gate that does not look, a test that cannot fail, a green that means nothing. Each one says what happens, why nobody noticed, and what to do instead. This is a sibling to `docs/one-rule-whoever-acts-v1.md`; both exist because a lesson kept in a chat log is a lesson nobody reads twice.

Nothing here is a rule. `AGENTS.md` holds the rules. This holds the traps.

## A green gate that does not look

### 1. A cancelled run is not a passed run

**What happens.** GitHub keeps one pending job per concurrency group and drops the older pending one when another run joins the group. `ui-e2e.yml` shares the `marketak-test` group with every job that writes to the test project, so a head that triggers four workflows at once can have its ui e2e dropped with no log at all. Three times in one afternoon a head showed "ui e2e: cancelled" beside a green CI, and it is easy to read the run list as green.

**Why nobody noticed.** The cancelled job has no log to open, so there is nothing to look at, and a PR with one grey check among ten green ones looks like noise.

**What to do instead.** Treat `cancelled` as "the gate did not happen", never as a pass. Re-dispatch the workflow by hand on the same head (`POST /actions/workflows/<file>/dispatches` with `ref`) once the group is free, and quote the run id in the merge note. The durable fix is for ui e2e to stop sharing that group; until then, a head is only green when a run that actually executed is green.

### 2. A gate is only proved by breaking it

**What happens.** `npm run typecheck` ran `tsc --noEmit`, whose include was `**/*.ts`. TypeScript's `.mts` is a different extension, so the ten `web/scripts/*.mts` cycle scripts were never in the program. A type error there was invisible to the gate meant to catch it.

**Why nobody noticed.** The command exits 0 either way. A typecheck that reads nothing looks exactly like a typecheck that found nothing.

**What to do instead.** Prove a gate by breaking the thing it is supposed to catch and watching it fail. `tsc --noEmit --listFiles` lists what is actually in the program, which is the cheapest check that a file is covered. And pick the break carefully: `const X = 42` where a string was expected still compiles in most positions - annotate (`const X: string = 42`) so the probe cannot pass for the wrong reason.

### 3. A golden regenerated from a broken build always passes

**What happens.** Apple's own button widget (`sign_in_with_apple`) draws its label with `fontFamily: '.SF Pro Text'` and `inherit: false`. The golden harness loads Roboto, Noto and Material Icons and nothing by that name, so every glyph became a missing-glyph box: the login frames showed a white pill with a black slab where "Continue with Apple" belongs. Regenerating the goldens from that build produced ten frames that pass their own test and look wrong to a human.

**Why nobody noticed.** The test was green. `flutter test` reported a golden mismatch only until somebody ran `--update-goldens`, after which the wrong frame became the expected one.

**What to do instead.** After regenerating a golden, look at the image, and measure where it changed: compare the new PNG against the committed one and take the difference bounding box. A change confined to the row you moved is the expected shape; a change anywhere else is the thing to stop for. Register a stand-in font under any platform family a widget names with `inherit: false`, and say in the PR that the frame shows a substitute typeface.

### 4. `flutter pub get` regenerates committed l10n files, and CI never compares them

**What happens.** `ci.yml`'s flutter-tests job runs `flutter pub get` per package and then analyzes and tests. It never diffs the tree afterwards, so a committed generated file can drift from its generator forever while every run is green. The `update-goldens` workflow does compare, which is why the drift surfaced there as "the update changed files outside test/goldens".

**Why nobody noticed.** Nothing looks. The generated file is committed, so the build uses whatever was committed, and the generator's opinion is never asked.

**What to do instead.** After `pub get`, `git status` the package's `lib/l10n/` and revert it before committing. When a generated file must change, change it in a commit of its own with the reason. The durable fix is a compare step after `gen-l10n` in flutter-tests, which closes the class rather than the instance.

### 5. A merge needs a ledger read, not a job colour

**What happens.** `apply-migrations` shares a concurrency group with every other job on the test project. A pending apply can be dropped, and the merge still looks green: main's database was one migration behind the repo, with the newest recorded file 0206 while 0207 sat in the tree. The same class of drop is what makes a cancelled apply invisible.

**Why nobody noticed.** The workflow's colour says the merge ran; nobody reads the ledger unless something is already wrong.

**What to do instead.** After a merge that carries migrations, dispatch `db-schema-audit` (or read the ledger directly) and quote the line: `LEDGER PRESENT: N recorded, newest <file>. A deploy from this checkout would apply 0 pending file(s)`. If the number did not move, dispatch `db-nightly` on main and read the ledger again. Note that `db-nightly` applies before it runs the suite, so a red suite does not mean the migrations did not land - read the apply section first.

## A test that cannot fail

### 6. A test that narrows its own scenario stays green

**What happens.** The menu cycle's step 5 asked the vendor account to approve its own pending edit and expected a refusal. That account held an approved admin role, so the approval succeeded through `is_admin()` and the step reported "approved (BAD)". It was then changed to ask a minted anonymous guest instead, which passes - but a guest is neither the vendor nor staff, so the scenario the control exists for stopped being asserted at all.

**Why nobody noticed.** The assertion text did not change and the run went green. The scenario had been quietly replaced by a weaker one.

**What to do instead.** Ask the question with the identity the rule is about: the vendor's own session holding `vendor_staff` for that vendor (that is step 6b now). When a fixture is the problem, fix the fixture, not the identity the test uses.

### 7. A fixture that is also an admin cannot prove a non-admin control

**What happens.** A seed's fallback ("the single account created in the last hour") made `cycle-vendor@`, `cycle-dash-vendor@`, `cycle-dash-customer@`, `e2e-customer@` and `e2e-rider@marketak.test` approved admins on the test project. Every control asked of those accounts passed through `is_admin()`, including ones that must be refused.

**Why nobody noticed.** The screens all worked. An admin row on a fixture makes a test pass, and a passing test is not a signal.

**What to do instead.** Every seed deletes its own fixtures' admin rows and then fails loudly if one survives. A guard that raises is worth more than a delete that might silently miss.

### 8. Shared-project state is part of the test

**What happens.** The dashboards cycle adds its customer fixture as a rider by email. Add Rider refuses an account whose rider role was rejected or revoked (`admin_money:use_restore`, by design), and that account had been left revoked by something between the last working run and today. Step 14 failed, `riderId` stayed null, and the delivery, ledger and settlement legs never executed at all - reported as PENDING, which reads like "not applicable" rather than "never ran".

**Why nobody noticed.** The cycle had not run since 5 Dec. The failure looked like a product refusal because it *was* a correct product refusal, aimed at a fixture in the wrong state.

**What to do instead.** A cycle resets its own fixtures to the state it expects before asking anything, and fails loudly if the reset did not take. Never special-case the error string to make it pass.

### 9. A product rule can change under a test that is not running

**What happens.** The restore-only rule landed on 15 Dec (`0185_rider_lock_order_and_restore_only.sql`): a revoked rider is restored, never approved again. The cycle's step 16 had been revoking and then approving, and it last passed on 5 Dec. The rule changed, the test did not, and nothing noticed because the test was not running.

**Why nobody noticed.** No gate connected the migration to the script that exercised the old flow.

**What to do instead.** Run the cycles nightly (they do now) and read a red as a product question first: has the rule changed, or is the code wrong? Keep the assertion's shape - revoke, then the way back the product actually offers - rather than deleting the step.

### 10. A step that never runs is not a step that passes

**What happens.** Because step 14 failed, step 16 never executed and 16b-16e and 17c reported PENDING. The money legs had been "there" for months and had asserted nothing since 5 Dec. A run that reports 44 PASS and 1 FAIL looks like a suite with one problem; it was a suite missing its entire money half.

**Why nobody noticed.** PENDING is not red, and the surrounding PASS lines read as coverage.

**What to do instead.** Treat PENDING as a hole and count it: if a leg's precondition is missing, that is a failure of the fixture, not a neutral outcome. When reading a cycle log, check that every numbered step appears.

## The environment

### 11. The SQL suite cannot run locally

**What happens.** CI's db job uses `postgis/postgis:16-3.4`. A local Postgres without PostGIS dies at the first geography column, so every SQL assertion costs a full CI cycle. Three assertions in one test file failed one cycle at a time for that reason.

**Why nobody noticed.** Until someone tries to run it, "the db tests run in CI" sounds like a convenience rather than a constraint.

**What to do instead.** Read the SQL assertions against the calls the test actually makes before pushing: how many rows the calls write, which identity the session carries at that point (`audit_log` is admin-only by policy, so an assertion after a claims change reads zero), and what state a new block leaves behind for later assertions.

### 12. A generated file replaced from memory loses keys

**What happens.** `create or replace` of a settings-key array (for example `public_settings_keys()`) silently drops any key an earlier migration added, because the new definition replaces the whole array. Reading the first definition in the tree gives the wrong answer - the last one in migration order is the truth.

**Why nobody noticed.** The array still exists and still returns keys; only some are missing.

**What to do instead.** When reading a settings array or any `create or replace` of a list, find the *last* definition in migration order and check it contains every key added since. A key missing there makes the feature fail closed in the app with nothing to see.

## Working with the tools

### 13. A head whose last commit came from a workflow token parks the next run

**What happens.** When `update-goldens` pushes its PNGs with the workflow token, the follow-up CI run on that head comes back `action_required` rather than running. It is not a failure and there is no log.

**Why nobody noticed.** It looks like a queued run.

**What to do instead.** Approve it: `POST /actions/runs/<id>/approve` with a write token. It is a token-permission artefact, not a gate that objected.

### 14. The run log needs a token; the annotations do not

**What happens.** The job-log download endpoint returns 403 without a token, and the HTML page has no log body, so a reader without credentials sees "red, run id, failing step 'run the cycle'" and nothing else.

**Why nobody noticed.** Whoever runs the workflow has a token.

**What to do instead.** Emit one `::error title=cycle step::<step> - <observed>` per failing step from the script itself, one line each with newlines flattened. The cycles do this now, and it is what makes a nightly red readable by a person or an agent without a credential.
