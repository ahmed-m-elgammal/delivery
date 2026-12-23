# reset-vendor-password

An admin sets a new password on a shop's owner login, from the shop's Manage sheet in the admin
dashboard (`/admin/vendors/`), and reads it off the screen once.

Why it exists: the console makes a shop's login when it makes the shop (`create-vendor-login`) and
had no way to change that password afterwards. The four original shops run on addresses on
`marketak.internal`, a reserved domain nobody can receive mail on, so the usual "forgot your
password" mail cannot reach them and a lost password is a shop locked out for good.

Why it is a function and not a button: changing a password on another account needs the project's
`service_role` key, and a browser must never hold one. The dashboard sends the signed-in admin's own
session here, and the key stays in this function's environment.

## What it does, in this order

1. Answers the browser's preflight (`OPTIONS`, 204) and puts the CORS headers on every reply.
2. Reads the caller's token from `Authorization: Bearer`. The body carries no user id.
3. Asks the auth server who the token belongs to (`GET /auth/v1/user`). No answer, no work.
4. Asks `user_roles`, **on the caller's own token**, for `role = 'admin'` and `status = 'approved'`.
   Everyone else gets `403` before anything is changed.
5. Reads the shop and its owner login on the service key. A shop that is not there is
   `404 vendor_not_found`; a shop with no owner login is `409 no_owner_login`, which the sheet words
   plainly instead of showing a failure. Both checks fail closed: an unreadable answer changes
   nothing.
6. **A body with no password is a read and stops here**: `200 {status: "owner", email}` and nothing
   is written. The sheet asks this when it opens, so the admin sees whose login he is about to
   change
   - and whether that address is a shop address on `marketak.internal` or someone's real mailbox -
     before he presses anything. It goes through the same admin check and the same owner checks, so
     a shop with no login answers the same sentence on both paths.
7. Sets the new password on that login with the admin API (`PUT /auth/v1/admin/users/{id}`, body
   `{password}` and nothing else, so the address, the confirmation and the metadata stay as they
   are). No mail is sent and no confirmation is attempted.
8. Writes the audit row with `admin_record_vendor_password_reset` (0239), **on the caller's own
   token**, so the database re-checks the admin role and that the login is that shop's owner at
   write time.

Only the password changes. The shop, its name, its type, its delivery mode, its menu, its branches
and its orders are not touched here, and the only database write is the audit row.

## Answers

A successful change is `200 {status: "reset", email}`. `email` is the owner's address, which the
sheet shows beside the password so the admin knows which login he is handing over; `null` when the
login has no address on file - the reset is done either way.

A successful read is `200 {status: "owner", email}`. Nothing has changed when that is the answer.

| Situation                                        | Answer                            | What the sheet says                                          |
| ------------------------------------------------ | --------------------------------- | ------------------------------------------------------------ |
| no token                                         | `401 missing_session`             | your session ended, sign in again                            |
| token the auth server refuses                    | `401 bad_session`                 | your session ended, sign in again                            |
| auth server unreachable                          | `502 auth_unreachable`            | the reset did not go through, try again                      |
| not an approved admin                            | `403 not_admin`                   | resetting a password needs an approved admin account         |
| role check could not be read                     | `502 role_check_failed`           | the reset did not go through, try again                      |
| body is not JSON, or no shop                     | `400 bad_body` / `400 bad_vendor` | check the password, then try again                           |
| a password is given but nobody could read it out | `400 bad_password`                | letters and digits, 12 to 72 characters                      |
| the shop is gone                                 | `404 vendor_not_found`            | that shop is gone, reload the screen                         |
| the shop has no owner login                      | `409 no_owner_login`              | make the shop a login first, then reset it                   |
| owner read failed                                | `502 owner_check_failed`          | the reset did not go through, try again                      |
| the login is gone from Authentication            | `409 login_gone`                  | the owner login is gone, make the shop a new login           |
| the auth server refused the password             | `502 reset_failed`                | the password was not changed, try again                      |
| **the password changed and the row did not**     | `502 audit_failed`                | the password was set, the trail did not record it, try again |

The last row is every failure of the record call, whatever the database's reason: `not_admin`,
`no_owner`, `no_vendor` and a broken call all answer `audit_failed`, and the reason goes to the
function log. The password is already the new one by then, so telling the admin "you are not an
admin" or "this shop has no owner" would be read as "nothing happened" and acted on in the wrong
place. A retry sets the same password again and writes the row.

## Tests

`deno test` in this directory: the order of the calls, every refusal above, that a non-admin changes
no password and writes no row, that a read changes nothing, that the password is set before the row
is written, and that no log line ever carries the password. `supabase.ts` is covered with a fake
`fetch`, so the URLs, methods and headers are asserted without a network.
