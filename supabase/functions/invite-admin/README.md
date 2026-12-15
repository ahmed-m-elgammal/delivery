# invite-admin

An existing admin invites a new admin by email from the dashboard, and the role is granted on the
spot. The screen is `/admin/admins/`.

Why it is a function and not a button: creating a login needs the project's `service_role` key, and
a browser must never hold one. So the dashboard sends the signed-in admin's own session here, and
the key stays in this function's environment.

## What it does, in this order

1. Answers the browser's preflight (`OPTIONS`, 204) and puts the CORS headers on every reply: the
   dashboard is on Cloudflare Pages and this is on Supabase, so every call is cross-origin.
   `Access-Control-Allow-Origin: *` is deliberate - this endpoint reads no cookie, so there is no
   ambient credential to ride; the credential is the `Authorization` header, and the admin check is
   server-side.
2. Reads the caller's token from `Authorization: Bearer`. The body carries no user id and none is
   accepted.
3. Asks the auth server who the token belongs to (`GET /auth/v1/user`). No answer, no work.
4. Asks `user_roles`, **on the caller's own token**, for `role = 'admin'` and `status = 'approved'`.
   That is the question `is_admin()` asks (0017). Everyone else gets `403` before an invite is sent.
5. `POST {email}`:
   - a **new** address is invited with GoTrue, and the role is granted **by the id GoTrue answered
     with**, never by address. Two logins can share an address (a Google one and an email one), and
     an address-keyed grant can land on the wrong account.
   - an address that **already has a login** is not promoted: the answer is
     `409 {error:"exists", user_id, name, already_admin}` and nothing is written.
6. `POST {email, confirm_user_id}`: the admin has seen whose account it is and said yes. The login
   is resolved again and must still be that same id, then `grant_admin(user_id, caller)` runs.
   `grant_admin` re-checks the caller's admin role at write time and writes an `admin_granted` audit
   row.

## Answers

| Situation                                  | Answer                                                    | What the screen says                                                                      |
| ------------------------------------------ | --------------------------------------------------------- | ----------------------------------------------------------------------------------------- |
| preflight                                  | `204`, CORS headers                                       | nothing: the browser proceeds                                                             |
| not signed in / bad token                  | `401 missing_session` / `401 bad_session`                 | your session ended, sign in again                                                         |
| signed in, not an approved admin           | `403 not_admin`                                           | you are not an admin                                                                      |
| no address, or not an address              | `400 bad_email`                                           | check the address                                                                         |
| invited and granted                        | `200 {email, role, status, already_admin, invited: true}` | invite sent, role is on                                                                   |
| the address already has a login            | `409 exists` + the account                                | "X already has a login. Make that account an admin?"                                      |
| confirmed, and that account was granted    | `200 {invited: false}`                                    | the role is on                                                                            |
| the account changed between the two steps  | `409 changed`                                             | start again                                                                               |
| the login has never been confirmed or used | `409 never_signed_in`                                     | that is not someone who has this address yet; ask them to sign in once, then invite again |
| the invite failed (rate limit, mailer)     | `502 invite_failed`                                       | the invite did not go, nothing changed                                                    |
| a login with no profile row                | `409 no_login`                                            | the invite is out; they must sign in once, then invite again                              |
| the database refused the grant             | `502 grant_failed`                                        | the role was not granted                                                                  |

The last one matters: the invite is already in the world, so the answer says so instead of claiming
nothing happened.

## No address rule

Any address is fine. Admins and vendors are staff, not customers, and `marketak.com` is not ours.
The only thing this function asks of an address is that it looks like one.

## Tests

`invite_test.ts` runs the whole order with the calls faked, including that a non-admin causes no
invite and no grant. `supabase_test.ts` pins the four real calls: which url, which key, which token,
and that a 422 from GoTrue means "already has a login" rather than a failure.
