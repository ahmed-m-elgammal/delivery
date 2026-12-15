# invite-admin

An existing admin invites a new admin by email from the dashboard, and the role is granted on the
spot. The screen is `/admin/admins/`.

Why it is a function and not a button: creating a login needs the project's `service_role` key, and
a browser must never hold one. So the dashboard sends the signed-in admin's own session here, and
the key stays in this function's environment.

## What it does, in this order

1. Reads the caller's token from `Authorization: Bearer`. The gateway verifies the JWT (the deploy
   job does **not** pass `--no-verify-jwt`), and the body carries no user id and none is accepted.
2. Asks the auth server who the token belongs to (`GET /auth/v1/user`). No answer, no work.
3. Asks `user_roles`, **on the caller's own token**, for a row with `role = 'admin'` and
   `status = 'approved'`. That is the question `is_admin()` asks (0017), asked once more at the edge
   so a caller who is not an admin never reaches the invite. Everyone else gets `403`.
4. Invites the address with GoTrue (`POST /auth/v1/invite`), on the service key. This creates the
   login and mails the invite; 0191's trigger writes the profile row from that insert.
5. Calls `grant_admin(email, caller)` (0192) on the service key. That function is the one writer of
   the admin role, and the Grant admin workflow calls the same one.

## Answers

| Situation                              | Answer                                              | What the screen says                                         |
| -------------------------------------- | --------------------------------------------------- | ------------------------------------------------------------ |
| not signed in / bad token              | `401 missing_session` / `401 bad_session`           | your session ended, sign in again                            |
| signed in, not an approved admin       | `403 not_admin`                                     | you are not an admin                                         |
| no address, or not an address          | `400 bad_email`                                     | check the address                                            |
| invited and granted                    | `200 {email, user_id, role, status, invited: true}` | invite sent, role is on                                      |
| the address already had a login        | `200 {…, invited: false}`                           | no invite was needed, the role is on                         |
| the invite failed (rate limit, mailer) | `502 invite_failed`                                 | the invite did not go, nothing changed                       |
| a login exists but has no profile row  | `409 no_login`                                      | the invite is out; they must sign in once, then invite again |
| the database refused                   | `502 grant_failed`                                  | the role was not granted                                     |

The last one is the one to watch: the invite is already in the world, so the answer says so instead
of claiming nothing happened.

## No address rule

Any address is fine. Admins and vendors are staff, not customers, and `marketak.com` is not ours.
The only thing this function asks of an address is that it looks like one.

## Tests

`invite_test.ts` runs the whole order with the calls faked, including that a non-admin causes no
invite and no grant. `supabase_test.ts` pins the four real calls: which url, which key, which token,
and that a 422 from GoTrue means "already has a login" rather than a failure.
