# create-vendor-login

Adding a vendor in the admin dashboard also makes that shop's login, in the same action, and links
it as the shop owner. The screen is `/admin/vendors/`; the address rule and the password live in
`rules.ts`.

Why it is a function and not a button: creating a login needs the project's `service_role` key, and
a browser must never hold one. The dashboard sends the signed-in admin's own session here, and the
key stays in this function's environment.

## What it does, in this order

1. Answers the browser's preflight (`OPTIONS`, 204) and puts the CORS headers on every reply.
2. Reads the caller's token from `Authorization: Bearer`. The body carries no user id.
3. Asks the auth server who the token belongs to (`GET /auth/v1/user`). No answer, no work.
4. Asks `user_roles`, **on the caller's own token**, for `role = 'admin'` and `status = 'approved'`.
   Everyone else gets `403` before anything is created.
5. Reads the shop's own row on the service key for its English name and slug, and asks
   `vendor_staff` whether the shop already has an owner. A shop that has one is answered
   `409 owner_exists` and gets no second login. The check fails closed: an unreadable answer
   creates nothing.
6. Creates the login with the admin API, `email_confirm: true`, on the address built from the
   English name: lowercase, spaces and punctuation to underscores, then `@marketak.internal`. A
   name already taken gets a number (`pizza_corner_2`, `pizza_corner_3`, up to ten). No
   confirmation is attempted and no mail is sent, so the project's own "Confirm email" switch
   stays on: this account is simply created past it.
7. Links it with `admin_assign_vendor_staff_by_email`, **on the caller's own token**, so the
   database re-checks the admin role at write time and writes its audit row.
8. If the link fails, deletes the login it just made and answers `502 link_failed`. A login left
   with no shop is the one state this function exists to avoid.

## The address the admin names instead

`POST {vendor_id, existing_email}` links that login as the owner and creates nothing, for a shop
whose login already exists. No password is needed or read.

## Answers

| Situation                                   | Answer                                                    | What the screen says                                          |
| ------------------------------------------- | --------------------------------------------------------- | ------------------------------------------------------------- |
| preflight                                   | `204`, CORS headers                                       | nothing: the browser proceeds                                 |
| not signed in / bad token                   | `401 missing_session` / `401 bad_session`                 | your session ended, sign in again                             |
| signed in, not an approved admin            | `403 not_admin`                                           | you are not an admin                                          |
| no shop id                                  | `400 bad_vendor`                                          | the form did not say which shop                               |
| password shorter than 12 or longer than 72  | `400 bad_password`                                        | the password is the wrong length                              |
| the named address is not an address         | `400 bad_email`                                           | check the address                                             |
| the shop is not there                       | `404 vendor_not_found`                                    | that shop is gone; reload the list                            |
| the shop already has an owner login         | `409 owner_exists` + `email`                              | this shop already has an owner                                |
| ten addresses, all taken                    | `409 no_address`                                          | rename the shop in English and try again                      |
| the named address has no login              | `409 no_login`                                            | no login with that address                                    |
| made and linked                             | `200 {status: "created", email}`                          | the shop and its login are ready                              |
| an existing login linked                    | `200 {status: "linked", email}`                           | that login now runs the shop                                  |
| the login could not be made                 | `502 create_failed`                                       | no login was made, nothing changed                            |
| the link failed, the login was removed      | `502 link_failed`                                         | no login was made, nothing changed                            |
| the link failed and the login is still there| `502 link_failed_login_kept` + `email`                    | that address exists with no shop; delete it in Authentication  |
| the owner check could not be read           | `502 owner_check_failed`                                  | nothing was created; try again                                |
| the auth server could not be reached        | `502 auth_unreachable`                                    | nothing was created; try again                                |

## No mail, ever

The domain is `marketak.internal`. `internal` is reserved, nobody can buy it, and no mail is
delivered there, so a confirmation, an invite or a password reset for one of these addresses
cannot leave the project even by accident.

## Tests

`login_test.ts` runs the whole order with the calls faked: the admin gate, the address and its
numbers, the rollback, the shop that already has an owner, and the address the admin names.
`rules_test.ts` pins the address rule. `supabase_test.ts` pins the real calls: which url, which
key, which token, and that a 422 from the auth server means "taken, try the next number".
