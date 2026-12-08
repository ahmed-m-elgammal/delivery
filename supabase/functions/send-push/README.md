# send-push

Delivers one order status notification through Firebase Cloud Messaging.

The database calls it (migration 0047, `dispatch_notification`) with `{"notification_id": "<uuid>"}`
after it writes a `notifications` row. The function reads that row and the customer's
`device_tokens` with the service role key, sends one FCM HTTP v1 message per token, removes tokens
FCM says are dead, and marks the row `sent` or `failed`. A row that is not `pending` is skipped, so
a repeated call cannot push twice.

No translated text is sent (AGENTS.md rule 2). The message carries the status code and two native
string keys:

- title: `push_title_order`
- body: `push_status_<code>`, from `status_steps.text_key` (`status.on_the_way` becomes
  `push_status_on_the_way`; anything that is not a plain name becomes `push_status_updated`)

The app owns those strings in Arabic and English (Android `strings.xml`, iOS `Localizable.strings`),
so the phone shows the text in its own language even when the app is closed.

On Android the push names the channel `order_updates` (`CHANNEL_ID` in `payload.ts`). The app
creates it at startup (`OrderUpdatesChannel.kt`) with a localized name and description from
`strings.xml`, and the manifest names it as the FCM default. Never change that id after release: a
new id resets every customer's notification settings for the old one. The `data` block carries
`order_id` and `status_code` for the tap.

## Configuration

| Name                                        | Where            | Value                                                                                    |
| ------------------------------------------- | ---------------- | ---------------------------------------------------------------------------------------- |
| `FCM_SERVICE_ACCOUNT_JSON`                  | function secret  | the Firebase service account JSON (Firebase console, Project settings, Service accounts) |
| `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` | set by Supabase  | nothing to do                                                                            |
| `push_function_url`                         | `settings` table | `https://<project-ref>.supabase.co/functions/v1/send-push`                               |

The deploy workflow (`.github/workflows/deploy-functions.yml`) deploys the function with JWT
verification off (the database caller has no user token), sets the secret, and sets
`push_function_url`.

## Tests

`deno test` in this folder. The signing, the message shape, dead-token cleanup and the
no-double-send rule are covered without touching the network.

## Testing on a phone

A push exists only because an order changed state, and that is the whole test story:

- The only writer of a `notifications` row is the trigger in migration 0047, and it fires when
  `orders.derived_status` changes. Nothing else writes one: no client insert policy, no admin
  function, no test endpoint. So there is no way to send a push that is not a real order status
  change, and no button to press to see one.
- The phone also has to be allowed to notify. Android 13+ asks nothing until the app does, and the
  app asks in two places only: the sheet on the order tracking screen, and the Profile switch
  (`packages/settings`). Without that grant no token is registered, the function finds no device and
  marks the row `failed`, and nothing reaches the phone.
- To exercise it end to end today, a real order of the customer's has to move a status. The row id
  can then also be posted to the function by hand (`{"notification_id": "<uuid>"}`), which is the
  same call the trigger makes through pg_net.
- The function's answer is FCM accepting the message, not the phone showing it. There are no
  delivery or display receipts, so a `sent` row means sent, not seen.
