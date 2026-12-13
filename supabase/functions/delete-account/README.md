# delete-account

Deletes the login behind a customer's account. The app calls it from Delete account in the profile.

`delete_my_account()` (0174) anonymizes the profile, clears the saved address and drops the push
tokens, but it cannot remove the `auth.users` row: that is an admin API call. Without this function
the customer could sign in again with the same Google or Apple identity and land back on their own
anonymized row, which Apple reads as deactivation, not deletion (5.1.1(v)).

## What it does, in this order

1. Confirms the caller's token with the auth server (`GET /auth/v1/user`) and takes the uid from
   there. The request body carries no user id and none is accepted.
2. Runs `delete_my_account()` with the caller's own token, so the refusals the app already knows
   still apply unchanged: an order on the way, a rider's cash, a rider's part in flight. Personal
   data has one writer, and this is it.
3. Deletes the login with the service role (`DELETE /auth/v1/admin/users/{uid}`).

The order rows, the ledger and the order history stay. They keep pointing at the `users` row, which
is now a tombstone with no name, email or phone. A new sign-up with the same number opens a new
account: the provider hands back a new auth user, the sign-in trigger inserts a new `users` row, and
nothing reads the tombstone.

## When a step fails

| Step                                                  | Answer                                                                | What the phone does                                    |
| ----------------------------------------------------- | --------------------------------------------------------------------- | ------------------------------------------------------ |
| the database refuses                                  | `409` with the code (`active_order`, `cash_unsettled`, `active_part`) | stays signed in, nothing deleted, may try again        |
| the account has no profile row (`profile_missing`)    | the login is still deleted; `200`                                     | the deletion completes: nothing to anonymize or keep   |
| the login delete fails                                | `502 {"error":"login_not_deleted","retryable":true}`                  | stays signed in, may try again                         |
| the token will not confirm and the login still exists | `401`                                                                 | signs out locally; the account is not reported deleted |
| the token will not confirm and the login is gone      | `200 {"deleted":true,"already":true}`                                 | the lost answer is resolved as deleted                 |

The profile is anonymized before the login is deleted, so a `502` leaves an account that is already
anonymous and can no longer order. `delete_my_account()` is repeatable (0174): the retry runs the
same sweep again and then deletes the login, instead of refusing with `profile_missing` and leaving
the account half-deleted.

The phone drops its session only after the function answers `200`. A failure leaves the session and
the screen as they were, so the customer can retry rather than lose the screen with the account
still alive.

## Configuration

| Name                                | Where           | Value         |
| ----------------------------------- | --------------- | ------------- |
| `SUPABASE_URL`, `SUPABASE_ANON_KEY` | set by Supabase | nothing to do |
| `SUPABASE_SERVICE_ROLE_KEY`         | set by Supabase | nothing to do |

The deploy workflow (`.github/workflows/deploy-functions.yml`) deploys the function with the JWT
check on: the caller's own token decides whose login is deleted.

## Tests

`deno test` in this directory, also run by the `functions` job in `.github/workflows/ci.yml`. The
tests inject the auth server and the database, and cover the order of the two steps, a refusal
passed back untouched, a failed login delete reported as a retryable failure, the retry after a lost
answer, and that the deleted id is the verified one and never one from the request body.

The database half is `supabase/tests/120_delete_my_account_removes_login.sql`: the login row can be
deleted without the order blocking it, the tombstone survives with the order pointing at it, a
repeat delete finishes, and a new sign-up with the same phone opens a new row.
