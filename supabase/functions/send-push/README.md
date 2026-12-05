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
