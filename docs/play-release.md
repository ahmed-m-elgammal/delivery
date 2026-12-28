# Test and production: the Android store bundle

`android-aab.yml` builds the bundle that goes to Google Play. This page says how
it knows which backend it is building for, and why that question has exactly one
answer per run.

## One value, resolved once

The workflow asks for `app_env` when it is dispatched, and resolves it in the
job's own `env` block:

```yaml
env:
  APP_ENV: ${{ inputs.app_env || 'prod' }}
```

Every step that cares reads that variable: the step that picks the backend URL
and key, the guard that refuses a test build in front of a store, the step that
records the backend on a tag, and the menu photo gateway address. No step
carries a default of its own. Before this, the build read `|| 'test'` while the
guard and the record read `|| 'prod'`, so a push built the test project and was
recorded as production: the build and the checks disagreed, which is worse than
either default being wrong.

## A push does not build

The `push: branches: ['play/aab-*']` trigger carries no inputs at all, so there
is no environment to read. Rather than guess, the first step refuses:

> this lane builds a store bundle and only runs when it is dispatched with an
> environment

A branch that wants a bundle is dispatched by hand, with `app_env` named.

## What each choice means

| `app_env` | Backend | Allowed without `allow_test_store_build` |
| --- | --- | --- |
| `prod` | the production Supabase project | yes |
| `test` | the test project | no |

`allow_test_store_build` exists for the rare case where a test build has to go
to a store on purpose; without it a `test` run stops at the guard, before
anything is built. A `prod` run also checks that `SUPABASE_PROD_URL` and
`SUPABASE_PROD_PROJECT_REF` name the same project, because a bundle labelled
production that quietly compiled the test project would look right and be wrong.

## The two ledgers

- `release-env-<version>+<code>` records which backend a version was built with.
  A version cannot change its backend: the record refuses a second answer and
  asks for a new version instead. A patch lane refuses a version with no record
  at all, because a patch carries its dart-defines to phones that already have
  the app. Android's lane has done that since it was written
  (`shorebird-patch.yml`); the iOS lane printed a note saying the record decided
  it and read nothing, and is being fixed in its own branch.
- `play-v<versionName>-<versionCode>` records a versionCode that has been used,
  so one can never be built twice. Both tags are pushed by the workflow.

Nothing in this lane uploads to Play. It builds the bundle, proves what is in
it, and records the two tags; the upload is a separate, human act.
