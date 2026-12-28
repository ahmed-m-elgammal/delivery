# The admin console, v2: shadcn/ui, and the power an operations team needs

Written 28 December 2026 against `main` at commit `0d0d764`, by reading the code in
`web/` and the docs it already carries. Nothing here is built and nothing is changed.
Every claim about what the console does today names the file it comes from, so you can
check it.

Two questions, answered in this order:

1. **shadcn/ui.** What adopting it really means in this console, whether a wholesale
   migration is right, and whether it would hurt the Arabic side.
2. **Power.** What a Talabat-class console does that ours does not, ranked by what
   actually hurts an operation, and the sequence to close it.

---

# The short version

**What you have is better than you probably think.** The console is not a prototype. It
is 21 routes, 25,211 lines, 71 admin server functions and 178 test files, and its money and
measurement side is stronger than most consoles in this market: an append-only ledger,
integer piasters, settlements for riders and vendors, an audit trail with field-by-field
diffs, about 70 settings you can change without a release, and numbers that reconcile to
the order they came from.

**What it is not is a control room.** It measures the operation very well and steers it
very little. Six things hurt today, and every one of them ends in the same place: you
open the database, or you wait for a shop to answer its phone.

**shadcn/ui: adopt it, but not as a rewrite.** Take it for new screens and for the
handful of parts where it buys real behaviour (dialogs, menus, dropdowns, tables). Do
not convert the 21 screens wholesale. That conversion would cost weeks, buy you nothing
a customer or an operator can feel, and put the Arabic layout at risk for no reason. The
honest verdict is in Part 2, with the three options and what each costs.

**Arabic does not have to regress, and the rules that keep it from regressing are
written down in Part 2.** shadcn supports right-to-left properly. It does it with a
different mechanism than ours, and that difference is exactly where the break would
happen.

**The order I would work in:** one small foundation step, then the three control screens
that pay for themselves (dispatch, the shop's menu, the customer), then the console
learning to ring, then the things that only matter at ten times today's volume.

**Three decisions are yours** (Part 5): how far shadcn goes, whether an admin may edit a
shop's menu, and what blocking a customer does.

**Nothing here starts until you say go.** The rule for this repo is the plan first, then
your word, then the build.

---

# Part 1: What the console is today

## The shape of it

| Layer | What it is | Where |
| --- | --- | --- |
| Framework | Next.js 15 App Router, React 19, strict TypeScript | `web/package.json` |
| Build | Static export to Cloudflare Pages. No server rendering, no server actions | `web/next.config.mjs` |
| Data | Supabase JS on the signed-in admin's own session, every read and write an `admin_*` function | `web/src/features/*/data/supabase-*.ts` |
| Styling | CSS Modules, 10,371 lines, with a token layer generated from one JSON file | `web/src/theme/`, `docs/design/tokens.json` |
| Components | 27 shared parts, hand built, no component library | `web/src/components/ui/` |
| Icons | Inline SVG, one set, no font, no emoji | `web/src/components/ui/icons.tsx` |
| Language | 106 dictionaries, 1,439 admin strings, Arabic default and English the switch | `web/src/i18n/` |
| Charts | Hand-built SVG with an admin-surface variant | `web/src/components/charts/` |
| Maps | MapLibre, used for the vendor map and the branch pin only | `web/src/features/map/` |

There is no Tailwind, no Radix, no shadcn, no react-query, no state library, and no
component kit. Everything is written here, on purpose, in one house style.

## How one screen is built

Every screen is a folder with three parts, the same split the Flutter app uses
(`AGENTS.md` rule 1):

- `domain/` holds the types, the rules and the repository interface. No network, no
  React.
- `data/` holds two implementations: the Supabase one, and a fixture for a build with no
  backend. `data/index.ts` picks one at build time.
- `presentation/` holds one hook per screen plus the components that draw it.

So `web/src/features/admin-orders/` is a repository interface of nine calls
(`domain/orders-repository.ts`), a Supabase implementation that is 93 lines
(`data/supabase-orders-repository.ts`), and a hook of 258 lines that owns filtering,
paging, the stale banner and the writes (`presentation/useAdminOrders.ts`). Components
only render state.

That discipline is worth protecting. It is why the test suite can check rules without a
browser, and why a rewrite of the look can leave the behaviour alone.

## How data and state work

- One snapshot, then events. The live board reads once and then listens to Realtime;
  lists, reports and settings read once per view. No polling anywhere
  (`docs/dashboard-realtime.md`).
- Paging is keyset on the server, not offset. The orders list asks for a page and a
  cursor, and says "5 of 42" when the server gives a total
  (`data/supabase-orders-repository.ts`).
- No cache layer and no optimistic updates. Every action waits for the server and takes
  its answer. A failed refresh keeps the rows and says they may be old
  (`components/ui/stale-state.ts`).
- The browser never decides money. Totals, fees, promos and ledger rows are computed in
  Postgres, in integer piasters.
- There is no installable app: no manifest and no service worker route in `src/app/`,
  and nothing calls the browser's notification API. The console is a tab.

## The 21 routes

20 in the sidebar, plus the console's own sign-in.

| Screen | Route | What it does today |
| --- | --- | --- |
| Overview | `/admin/` | Today's orders, delivered, lost, sales, income, with a drill-down to the orders list and a CSV |
| Live board | `/admin/board/` | Open orders live over Realtime, assign a rider, cancel |
| Orders | `/admin/orders/` | Search by period, status, kind and text; release a hold; record a refusal |
| Vendors | `/admin/vendors/` | Create a shop and its login, edit name and type, suspend and activate, branches, pin the branch |
| Menu approvals | `/admin/approvals/` | Approve or reject a shop's menu and price edits |
| Riders | `/admin/riders/` | Create, approve, reject, link to a shop, access codes |
| Refusals | `/admin/refusals/` | The decisions, who paid, the payer policy, and the customer waiver |
| Cash settlement | `/admin/settlements/` | Rider and vendor accounts, statements, settle, pay out |
| Customers | `/admin/customers/` | Who refused, who is flagged, who is blocked, totals |
| Promos | `/admin/promos/` | Platform promos, a shop's promos, approve or reject |
| Offers | `/admin/offers/` | The pop-up cards the app shows |
| Analytics | `/admin/analytics/` | Cash position and what is at risk, revenue net of promo cost, rider economics |
| Growth | `/admin/growth/` | What each promo did against a baseline, vendor margin, customer trend |
| Dispatch | `/admin/dispatch/` | Demand by hour and weekday, parts waiting for a rider, stuck parts |
| Stuck orders | `/admin/stuck/` | Parts past their step's limit, and who they wait on |
| Ops | `/admin/ops/` | Median accept, prep and ride times, by day, shop and rider; shop quality; refusal cost |
| Audit log | `/admin/audit/` | Every admin action, with what each field was and what it became |
| Settings | `/admin/settings/` | 69 values, with history |
| Admins | `/admin/admins/` | Invite another admin |
| Announcements | `/admin/notifications/` | Write a push in both languages, see the reach, confirm a large send |
| Sign-in | `/admin/login/` | Email and password; the admin role is a row, not a domain |

## What is genuinely strong

Seven things I would not trade away in a redesign:

1. **The money trail closes.** Append-only ledger, integer piasters, a payer map per
   refusal reason, settlements that close a shift, and a customer debt that blocks the
   next order. `docs/admin-dashboard-v1.md` writes the refusal payer map out line by
   line, and the code matches it.
2. **Approvals are real.** A shop cannot move a price or a menu on its own. Two changes
   are live by your word (a photo, the sold-out switch) and everything else is a pending
   row an admin approves.
3. **The audit log is field-level.** `tests/adminAuditDiffKeys.test.ts` exists because
   the diff is part of the promise, not a log line.
4. **Settings instead of releases.** Fees, commission, timers, limits and flags are rows
   with history, not constants.
5. **The measurement is unusually deep for this size.** Median accept, prep and ride
   times split by shop and rider; late shares; promo effect against a baseline; vendor
   margin with the platform's own margin allocated; cash at risk by age. Most consoles
   ten times this size show less.
6. **Arabic is a first-class citizen, not a translation.** `dir="rtl"` at the document
   level, 34 stylesheets using logical properties against 2 that use physical ones, and
   Egyptian Arabic copy written as copy, not transliterated English.
7. **The tests are a real net.** 178 files, 21,609 lines. Domain rules, repository
   parsing, screen states, and 23 files that render actual DOM.

## What is thin

| Area | What is missing |
| --- | --- |
| Steering orders | Assign one order at a time, cancel, release a hold, record a refusal. No bulk action, no queue, no re-dispatch |
| Steering riders | Create and approve. No roster, no shift plan, no live position on the console, no supply figure (`ridersAvailable` is null until availability is recorded) |
| Steering shops | Edit a shop's fields, suspend it, approve its edits. No way to touch its menu |
| Steering customers | See who refused and who is blocked. No detail screen, no order history, no address, and no control that blocks |
| Steering the city | Service area is two label settings (`supabase/migrations/0054_service_area.sql`: "no distance cap and no boundary") |
| Speed of use | No global search, no command palette, no saved filters, no bulk selection, no keyboard shortcuts. 20 destinations |
| Knowing something is wrong | Stuck orders and dispatch gaps are pages you must open. Nothing rings |
| Reporting | CSV on some screens. No scheduled report, no email, no 90-day view |
| Trust between admins | One flat role. Every admin can settle cash, change settings and invite another admin |

---

# Part 2: shadcn/ui, honestly

## What it actually is now

shadcn/ui is a set of component source files that a tool copies into your repository.
You own the files and you edit them. It is built on Radix primitives for behaviour
(dialogs, menus, popovers, selects) and styled with Tailwind CSS. It is themed through
CSS variables with a fixed vocabulary: `background`, `foreground`, `card`, `popover`,
`primary`, `secondary`, `muted`, `accent`, `destructive`, `border`, `input`, `ring`, plus
`chart-1` to `chart-5` and a set of `sidebar-*` values.

Two things changed recently that matter for us. It is no longer purely copy-paste: the
manual install adds a `shadcn` package and imports `shadcn/tailwind.css`. And it now has
presets, generated at `shadcn/create`, with named styles (`base-nova`, `radix-nova`, and
so on).

Sources, read today:
[installation](https://ui.shadcn.com/docs/installation/manual),
[theming](https://ui.shadcn.com/docs/theming),
[RTL](https://ui.shadcn.com/docs/rtl).

## What adopting it would replace here

It would replace the *insides* of about 12 of our 27 shared components, and the styling
approach for anything new. It would not replace:

- our token file and the brand it encodes (`docs/design/tokens.json`, 511 lines, every
  colour with a stated role, crimson and not talabat orange-red, light mode only),
- our dictionaries and 1,439 admin strings,
- our shells, our charts, our icons, our data layer, our hooks, or a single rule of
  behaviour.

That is the important framing: shadcn is a look-and-behaviour kit for the component
layer. The console's value is not in that layer.

## What it assumes that we do not have

| It assumes | We have | What it costs |
| --- | --- | --- |
| Tailwind CSS | CSS Modules, 10,371 lines, 3,212 `var()` uses, 4 stray colour literals | A second styling system, and a build step we do not run |
| Its token vocabulary | A product vocabulary: `--color-primary-deep`, `--color-on-warning-soft`, `--color-quiet-surface`, generated from `tokens.json` | A mapping file, and the discipline to keep one source of truth |
| `cn` (clsx + tailwind-merge) | Plain className strings | Small, but it is another convention in the house |
| lucide icons | Our own set on a 24px grid, on purpose (`brand-v1.md`: no emoji, no network font) | Either a second icon set or work to make shadcn accept ours |
| `components.json`, a path alias | `@/*` already configured in `tsconfig.json` | Free |
| A utility-class mindset | Token discipline enforced by review, and a CI rule that caps file size | The real cost: see below |

## What it would give us that we do not have

1. **Behaviour we currently hand-roll.** Our `Sheet`, `ConfirmSheet` and `Tabs` are
   good, but they are ours: focus trapping, return focus, escape handling, scroll lock,
   aria wiring, all maintained by hand (`use-focus-return.ts`, `scroll-lock.ts` exist
   because of this). Radix has been through thousands of accessibility bugs we have not
   met yet.
2. **A data table.** shadcn's table recipe is built on TanStack Table: sorting, column
   visibility, selection, bulk actions. We have none of that, and it is exactly what a
   21-screen operations console needs most. This is the single biggest functional gain
   in the whole adoption.
3. **The overlays we do not have at all.** Combobox, multi-select, command palette,
   context menu, tooltip, toast, calendar date range. Today a day is typed into a masked
   field, day first in both languages (`components/ui/DateField.tsx`), and there is no
   calendar at all.
4. **Speed for new screens.** A new control screen is assembled, not written. Given the
   plan in Part 4 is mostly new screens, this compounds.
5. **A shared vocabulary with the outside world.** Any developer, and any agent, already
   knows these components.

## What it costs, in this repo's own numbers

| Item | Size | Note |
| --- | --- | --- |
| Admin code to touch | 25,211 lines, 87 `.tsx` files | Only if converted |
| Stylesheets | 10,371 lines, 5,502 of them admin and shared | Tailwind does not delete them; it sits beside them |
| Shared components | 27 | About 12 have a shadcn counterpart |
| Strings | 1,439 admin keys | Unchanged, but every converted component is re-checked in both languages |
| Tests | 178 files, 21,609 lines | 23 render DOM; the rest keep working |
| Bundle | Radix plus Tailwind output | A static export, so the browser pays it |

And the cost that does not show in a line count: **our token discipline is enforced by
the shape of the code.** Today a colour cannot be invented, because there is nothing to
type. In a utility-class world it is one keystroke: `text-[#c81e3a]`, `p-[13px]`. That is
how a design system dies, quietly, one screen at a time. If we adopt Tailwind, a lint
rule that bans arbitrary values is not optional.

## The Arabic question, plainly

You said the RTL work is not negotiable. So here is the honest answer.

**Adopting shadcn does not by itself break Arabic.** It supports RTL properly: with
`rtl: true` in `components.json`, its tool rewrites physical classes (`left-*`,
`right-*`) to logical ones (`start-*`, `end-*`), updates directional props, and flips
supported icons with `rtl:rotate-180`.

**But the mechanism changes, and the change is where the risk lives.** Today Arabic is
guaranteed at the document level: `dir="rtl"` on `<html>` in `src/app/layout.tsx`, and
logical CSS properties in one place. After adoption, direction also depends on
per-component classes and, for anything that renders in a portal, an explicit `dir` prop.
shadcn's own docs name both soft spots:

- The automatic RTL rewrite only applies to projects created through `shadcn create` with
  its new styles. Ours is an existing project, so it would need the migration path or a
  hand check of every converted component.
- There is a known bug in `tw-animate-css` where logical slide animations do not work,
  and the documented workaround is to pass `dir` to popover and tooltip content by hand.

So the three ways Arabic would actually regress, in order of likelihood:

1. **A portalled overlay opens the wrong way or aligns its content to the wrong edge**
   (dropdown, select, popover, tooltip, sheet). Fix: a rule that every portalled component
   receives `dir`, and a test that opens each one in Arabic.
2. **An icon points the wrong way.** Chevrons, arrows and back buttons. Fix: shadcn's
   `rtl:rotate-180` on the supported set, and a manual audit of ours.
3. **Arabic text inside a component that assumes left alignment**, most visibly in inputs
   and table cells with mixed Arabic and numbers, which is most of our data.

The rule that keeps all three from shipping: **a converted screen is reviewed in Arabic
first, on a phone, and no overlay merges without its `dir` check.** That is a rule we can
hold, because the review habit already exists here.

## Three options, with what each costs

### Option A, recommended: shadcn for new work, the old screens left alone

Add Tailwind and shadcn, map its tokens onto ours, and use it for the screens that are
new anyway (Part 4). Existing screens keep CSS Modules until they are rebuilt for another
reason. The two styling systems coexist: Tailwind only styles classes you actually use,
and CSS Modules stay exactly as they are.

- **Cost:** 4 to 6 working days for the foundation (Tailwind, config, token bridge, 8
  primitives, the table pattern, one pilot screen in both languages as the RTL proof).
  Then the new screens are built in it at no extra cost over building them anyway.
- **Risk:** medium, and concentrated in one pilot screen. The 21 existing screens are
  untouched, so the blast radius is one page.
- **What it buys:** the data table, the overlays, the a11y behaviour, and speed on
  everything new. And it answers your request without a migration project.
- **What it costs long term:** two styling systems in one app. That is real. It ends the
  day the last old screen is rebuilt, and every old screen that gets rebuilt for power
  (Part 4) is one less.

### Option B: primitives only, no Tailwind

Take Radix for behaviour and TanStack Table for the data table. Style them with our own
CSS Modules and our tokens. No Tailwind, no second styling system, no shadcn files.

- **Cost:** 5 to 7 working days, because every wrapper is written by hand and must carry
  our tokens.
- **Risk:** low on Arabic (nothing changes about how direction works).
- **What it buys:** about 80% of the functional gain of Option A.
- **What it does not buy:** the speed of assembling screens from a known kit, and the
  vocabulary. It also does not give you the thing you asked for by name.

### Option C: convert all 21 screens

- **Cost:** 3 to 4 weeks, and that is optimistic. 87 components, 5,502 CSS lines, 1,439
  strings re-checked twice, every screen re-reviewed on a phone in Arabic.
- **Risk:** high, and the risk is not spread evenly. It lands on the money screens and
  the order card, which are the ones with the least room for a visual regression.
- **What it buys:** one styling system, eventually, and a look that is more consistent
  than it already is.
- **My honest read: not worth it.** Nothing a customer or an operator can feel changes.
  The console does not look dated. It looks deliberate. Spending three weeks to make it
  look like every other shadcn app is the definition of work that does not pay.

**Recommendation: A.** If you want zero styling churn, B is a respectable answer and I
will not argue with it. C is the one I would refuse to start.

## What should never be converted, in any option

- **The shells** (`AdminShell`, `NavShell`). They are the responsive chrome: sidebar on a
  desk, bottom tabs and a drawer on a phone, RTL scroll handling, a focus trap that
  returns focus. A generic sidebar component would not know any of it.
- **The charts.** Hand-built SVG with an admin-surface variant under
  `[data-surface='admin']`, tuned to our tokens. A chart library would fight it.
- **The order card and the live board.** The densest domain logic on the console, and
  the most tested.
- **The money screens.** Settlements, payouts, statements. They are tables with rules
  attached, and they work.
- **The icons.** `brand-v1.md` says our own strokes, no emoji, no network font. Keep them.
- **The dictionaries and the formatters.** `web/src/lib/format.ts` is the only place a
  number becomes text, and it should stay that way.

---

# Part 3: Power. What Talabat-class means, and what actually hurts

## How I judged this

Two rules, applied to every candidate:

1. **Does it remove a place where you are the bottleneck?** At 40 to 100 orders a day and
   5 riders, the console's job is not to impress anyone. It is to let one person run a
   city from a phone without opening the database.
2. **What does it cost when it is missing?** A missing feature that produces a phone call
   is cheap. A missing feature that produces a customer with a debt they cannot clear, or
   a stalled order nobody saw, is not.

I ranked by that, not by what a big platform has. Where I use talabat as the reference, I
say what is public and what is my reading. Their partner side is documented: menu, hours,
promotions, ads, reports and multi-store management, with per-user access privileges
([developer.talabat.com FAQ](https://developer.talabat.com/en/documentation/catalog-api-faq),
[Partner App listing](https://apps.apple.com/us/app/talabat-partner/id6448633451)), and a
self-service ad platform with cost-per-click placements, targeted discounts and keyword
bids ([2024 capital markets day](https://ir.talabat.com/wp-content/uploads/2024/12/October-2024_Capital-Markets-Day_talabat-1.pdf)).
Their internal operations console is not public. Where I describe what an ops console
does, that is inference from what an operations team must do, and I say so.

## Tier 1: what hurts this week

### 1. There is no way to block a customer

`users.is_blocked` exists (`0002_users.sql:12`), `place_order` refuses a blocked customer
(`0035_place_order.sql:93`), the Customers screen counts who is blocked, and nothing in
the entire codebase writes the column. The screen says so itself:
"`is_blocked` the stored column; this list never writes it" (`0066_admin_customers.sql:14`).
There is no block function among the 71 `admin_*` functions.

**What it costs:** today, blocking a customer is SQL. That is the one thing an operations
console must never require, because it means the answer depends on you being at a
keyboard, and on remembering the exact syntax at 11pm.

**Note:** the waiver is already built. `admin_waive_customer` (0215) and the payer policy
editor are on the Refusals screen. `docs/open-items.md` still lists the waiver as parked
work, and that entry is out of date. Only the block is missing.

### 2. An admin cannot touch a shop's menu

There is no admin function that writes an item. The console creates a shop, edits its
name and type, suspends it, and approves the shop's own edits. That is the whole list.
It is a good rule and it has one failure: a shop that goes dark at 9pm, or puts a wrong
price on its front page, waits for the shop to wake up.

**What it costs:** your only lever is the shop's phone. Every platform that runs a city
gives its operations team a way to fix a menu. talabat's partner portal is the shop's
tool, but their operations side certainly can act on a store; that is inference, not a
published fact.

**This is a product decision, not a build.** The rule "the shop owns its menu" is in
`AGENTS.md` and the spec. Letting an admin edit it needs your word, and then a decision
about whether an admin edit goes through the same approval queue (it should not: an admin
edit that needs an admin approval is a loop).

### 3. Dispatch is a report, not a control

`/admin/dispatch/` shows demand by hour and weekday, the parts waiting for a rider, and
the parts stuck past their limit. It has no controls. `ridersAvailable` is null until
rider availability is recorded, and there is no roster to record it from. The console has
no rider map: MapLibre is used only for the vendor map and the branch pin.

**What it costs:** when two of five riders are sick, you assign one order at a time from
the board, with no view of who is where, who is carrying what, or who is about to finish.

### 4. The console cannot ring

No browser notification, no installable app, no admin alert inbox. `/admin/stuck/` is a
page you must remember to open. Announcements go out to customers; nothing comes in.

**What it costs:** an order that stalls at 21:40 is found at 22:30, if you happen to look.
At five riders you are the operations team, and your phone is the only alerting system
you have.

### 5. There is no customer screen

`/admin/customers/` is a table: refusals in the window, flagged, blocked, total, and the
top refusers. There is no customer detail: no address book, no order history, no call
button, no note.

**What it costs:** the confirmation call, which the whole refusal flow depends on, has no
screen to run from. You open the order, read a name and a phone number, and call.

### 6. One admin role

`user_roles` has four values (`customer`, `rider`, `vendor_staff`, `admin`) and no scopes
(`0002_users.sql:22`). Every admin can settle cash, change the commission, suspend a
shop and invite another admin.

**What it costs:** today, nothing, because there is one admin. The day you hire a
dispatcher, you either give them the money screens or you keep doing dispatch yourself.
talabat's partner portal already has per-user privileges; that is the normal shape.

## Tier 2: what hurts at ten times the volume

| # | Gap | Why it waits |
| --- | --- | --- |
| 7 | **No zones.** The service area is two label settings, with no boundary, no per-area fee and no per-area hours (`0054`) | One city, one flat or per-km fee. Becomes real with a second area or a fee that should differ by neighbourhood |
| 8 | **No rider roster.** Shifts exist per rider and a settlement closes one (`0188`, `0322`), but no screen plans who works tomorrow | Five riders you know by name. At twenty you cannot hold it in your head |
| 9 | **No batching.** `rider_max_active_claims` is a setting and it is 1. The rider app is built queue-shaped | One bag at a time is right at this volume. It stops being right when riders idle between orders |
| 10 | **No bulk, no saved views, no global search.** 20 destinations, one filter at a time | With 40 to 100 orders a day you can read the list. With 300 you cannot |
| 11 | **Reporting stops at the screen.** CSV on some screens, no scheduled report, no email, no 90-day view | You are the reader. The day someone else needs the numbers, they need a file at 8am |
| 12 | **Promotions are flat.** Platform and vendor promos with approval, and a promo-effect report against baseline. No segment targeting (new, lapsed), no budget cap, no stacking rule screen, no merchandising slot beyond the pop-up table | With a few hundred customers, a code for everyone is fine. Targeting needs a base to target |

## Tier 3: what not to build, and why

- **An auto-dispatch algorithm.** You decided against assigning by distance on 3 Dec: every
  online rider sees the list, nearest first, and takes one. That is the right call at five
  riders, and a scoring engine would be a machine to tune and distrust.
- **An ad auction.** Cost-per-click placements, premium positioning, keyword bids. All of
  it needs thousands of partners before a pound of ad spend means anything.
- **A subscription.** A discount with extra steps at a few hundred customers.
- **A wallet or credit.** Cash on delivery is a rule. The waiver plus a cancelled line
  covers what a wallet covers here.
- **Dark stores, a 15-minute promise, 6,000 SKUs.** Already argued in
  `docs/research-competitive-gaps.md`, and the reasoning holds.
- **Multi-city operations, franchise hierarchies, an account manager per vendor.** You are
  the account manager. Build the screen that makes that comfortable, not the org chart.

## Where you are already ahead

Worth saying, because the plan below is easy to read as a list of failures:

- **Nobody in your town has this.** talabat does not list Arish, Breadfast is Cairo and
  three other cities, and what you compete with locally is ride apps that also deliver.
- **Your money trail is better than the category.** A vendor can see what they are owed
  and why, line by line, including refused food. Most marketplaces show a partner a total
  and a date.
- **Your approvals and audit trail are stronger than a partner portal's.** Field-level
  diffs on every admin action, with the previous value.
- **Your settings surface is real.** 69 values with history. A big platform ships a
  release for what you change on a Tuesday.
- **Your measurement is deeper than it needs to be at this size**, which means the numbers
  are already there when you need them.

---

# Part 4: The plan

Six steps, the first of which is decisions. Each one says what it unlocks, what it costs,
and how you know it is done.
Costs are estimates in working days of build, and they assume the work is done the way
this repo already works: one branch, one PR, tests, both languages, a phone check.

## Step 0: the decisions and the guardrails (1 to 2 days)

Nothing user-facing. This is what stops the rest from drifting.

- Your answer on shadcn scope (Part 5, decision 1).
- A token bridge: one file that maps shadcn's names onto ours, generated from
  `docs/design/tokens.json` the way `colors.generated.css` already is, so there is still
  exactly one place a colour is defined.
- The Arabic rules from Part 2 written into `AGENTS.md` as a hard rule: every portalled
  component takes `dir`; a converted screen is reviewed in Arabic first, on a phone.
- A lint rule that fails on arbitrary Tailwind values (`text-[#...]`, `p-[13px]`).
- A decision recorded on whether an admin may edit a shop's menu (Part 5, decision 2).

**Unlocks:** nothing you can see. **Prevents:** a design system that quietly forks into
two.

## Step 1: the foundation, and one screen as proof (4 to 6 days)

- Tailwind, `components.json`, the token bridge, and eight primitives: Button, Input,
  Label, Dialog, Sheet, DropdownMenu, Select, Toast.
- The data table pattern (TanStack), because it is the biggest functional gain and every
  control screen in Step 2 needs it.
- **One pilot screen converted end to end: `/admin/offers/`.** It is small (928 lines), it
  has a form, a table and a confirm, and it is low-stakes if something looks wrong. It is
  the RTL proof: same screen, Arabic and English, desk and phone, screenshots of all four.
- The CI checks: typecheck, tests, the file-size cap, the new arbitrary-value rule.

**Unlocks:** a way to build a screen in a day instead of three, and the evidence that
Arabic survives the change. **Done when:** the offers screen is indistinguishable in
Arabic from what it is today, and you have looked at the four screenshots.

## Step 2: the three control screens (8 to 12 days)

This is the step that changes how the console feels. All three are new screens, built in
the new layer, so Step 1 pays for itself here.

**2a. The dispatch room.** Replaces the read-only dispatch report with a board: riders
with their state (online, on a job, idle, position), orders waiting, and the two levers
that matter (assign, re-assign). A rider position map, if the rider app's location writes
are live enough to be honest about. Supply, demand and the gap, in one figure each.
**Unlocks:** running a shift from the console instead of the phone.

**2b. The shop's menu, for an admin.** Open a shop's catalogue, edit a price, hide an
item, add an item, move a category. An admin edit is live at once and writes an audit row,
because an edit that needs approval is a loop. Needs your word (decision 2). It reuses the
item library and the approval queue's own readers, so it is not a new data model.
**Unlocks:** the 9pm fix. Also the ability to onboard a shop's menu yourself when they
send you a photo.

**2c. The customer.** One screen per customer: orders, addresses, refusals, debt, notes,
a call button, and the two controls (block, waive). The waive exists on the Refusals
screen already; it belongs here too. The block is the build (Part 5, decision 3).
**Unlocks:** the confirmation call becomes a screen, not a phone number in a list.

**Done when:** each screen is reviewed by you in both languages on a phone, and each one
has replaced a place where you used to open the database or wait.

## Step 3: the console learns to ring (5 to 8 days)

- **An alert inbox**, with rules: a part stuck past its limit, a rider idle too long with
  orders waiting, a shop that has not accepted, a settlement that is overdue. The rules are
  settings, not constants, because the thresholds are already settings.
- **A notification that reaches your phone**: browser notifications with the tab open, and
  an installed app with a service worker so a closed tab still rings. This is the one place
  the console stops being a website.
- **A second admin role, and a re-check before money moves.** Two scopes to start:
  `dispatcher` (orders, board, dispatch, stuck) and `owner` (everything). Plus a
  confirmation step on settle and payout, because a mis-tap there is the most expensive
  mistake the console can make.

**Unlocks:** you stop being the alerting system. **Cost note:** the installed-app half is
the risky half on iOS, where web push has its own rules; the tab-open half is certain.

## Step 4: speed of use (4 to 6 days)

Global search (one box, finds an order code, a customer, a shop, a rider), a command
palette on a keyboard shortcut, saved filter views per screen, and bulk selection with
bulk actions on orders and on menu approvals.

**Unlocks:** at 300 orders a day, the console stops being a list you read.

## Step 5: depth, only when the volume asks for it (15 to 20 days, later)

Zones with boundaries and per-zone fees and hours. A rider roster for the week ahead.
Batching, with its rules. Scheduled reports by email. Vendor scorecards the shop can see
in its own dashboard. Segment targeting for promos. Each one is listed in Tier 2 above
with the trigger that makes it worth doing.

**Unlocks:** the things that only matter at ten times today's volume.

## The order, in one line

Decisions, then a foundation with one screen as proof, then the three screens where you
are the bottleneck today, then the console ringing, then speed, then depth.

**If you only have a week:** Step 1 and 2c (the customer, with block). That is the
smallest change that removes the most places where you currently need SQL.

## What this does to the vendor dashboard

The vendor side shares the same component layer and the same tokens. Whatever Step 1
decides, the vendor dashboard inherits it for free when it is next touched, and it must
follow the same Arabic rules. Nothing in this plan forces the vendor screens to change.

---

# Part 5: The decisions, and the assumptions behind them

## Three decisions that are yours

### Decision 1: how far shadcn goes

- **A, recommended:** new work only. Old screens stay as they are until they are rebuilt
  for another reason.
- **B:** behaviour only (Radix and a data table), keep our own styling everywhere.
- **C:** convert all 21 screens. I would not start this.

### Decision 2: may an admin edit a shop's menu?

Today: never. Every menu change is the shop's, and an admin approves it. Allowing an
admin edit means an admin can put a price on a customer's screen without the shop. It is
the single biggest control gap in the console, and it is a rule about who owns the menu,
so it is your call, not mine. If yes, the follow-up is whether an admin edit is live at
once (my recommendation) or goes through the queue (which would be a loop).

### Decision 3: what blocking a customer does

The column exists and the app already refuses a blocked customer at checkout. What is
missing is the control, and the rule behind it. Two things to settle:

- **Does a block stop an order that is already placed?** My recommendation: no. It stops
  the next order, and the current one is cancelled by the admin if it should be, with a
  reason on the audit trail.
- **Who can block, and can it be undone?** My recommendation: an `owner` scope only, with
  an unblock, and both on the audit trail.

## Assumptions I made, worth confirming

1. **The console stays one app for one city.** If a second city or a second brand is
   coming within a year, the zone work in Step 5 moves up and the nav changes shape.
2. **You are still the only admin.** If a dispatcher is hired this quarter, Step 3's
   second role moves to Step 2.
3. **Cash on delivery stays.** The waiver is the only credit-like control we need.
4. **Riders keep the "everyone sees the list, nearest first" model.** No auto-assignment
   is planned, so the dispatch room is a board with levers, not a scoring engine.
5. **Arabic is reviewed before English on every converted screen.** It is the only order
   that catches RTL breakage while it is still cheap to fix.
6. **Estimates above are build days, not calendar weeks**, and they assume the repo's
   existing workflow: one branch, one PR, tests, both languages, a phone screenshot for
   you to look at.

---

# Appendix: what I read, and what I could not check

**Read, in full or in the parts that matter:**

- `web/package.json`, `web/next.config.mjs`, `web/tsconfig.json`, `web/README.md`
- `web/src/theme/tokens.css`, `base.css`, `colors.generated.css`, `docs/design/tokens.json`
- `web/src/components/ui/` (27 components), `web/src/components/charts/`,
  `web/src/components/ui/nav-model.ts`
- `web/src/app/admin/` (21 routes) and every `web/src/features/admin-*` folder's domain,
  data and presentation files, at the level of interfaces and hooks
- `web/src/i18n/` (110 files), `web/src/lib/format.ts`
- `docs/admin-dashboard-v1.md`, `docs/spec-v3.1.md`, `docs/tech-stack-v1.1.md`,
  `docs/open-items.md`, `docs/rules-v1.md`, `docs/dashboard-realtime.md`,
  `docs/research-competitive-gaps.md`, `AGENTS.md`
- `supabase/migrations/` by filename, and in full: `0002_users.sql`,
  `0054_service_area.sql`, `0066_admin_customers.sql`, `0188_rider_shifts.sql`,
  `0215_refusal_admin_surfaces.sql`
- The 71 `admin_*` function names, the `money_*` ones beside them, and the 69 settings
  keys seeded across the migrations
- `web/tests/` (178 files, at the level of what they cover)
- shadcn's own docs for installation, theming and RTL, read on 28 December 2026
- talabat's partner portal FAQ and Partner App listing, and their 2024 capital markets day
  deck, for the partner-side feature set

**What I could not check:**

- **talabat's internal operations console.** Not public. Everything I say about what an
  ops console does is inference from the job, and marked as such where it matters.
- **Whether any of the shadcn RTL edge cases bite in our exact setup.** The pilot screen
  in Step 1 exists to answer that with evidence rather than opinion.
- **Whether the rider app's location writes are fresh enough for a live map.** The
  dispatch room in Step 2a depends on it; `rider_location_interval_s` is a setting, and
  the honest answer needs a day of real data.
- **The cost of a full conversion in calendar terms.** The estimate in Option C is build
  days. Review time in two languages on a phone is the part that usually doubles it.
