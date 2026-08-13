# Finances rework — tracking doc

> Working plan for the `feature/finances-rework` branch. **Temporary** — delete
> this file when the rework lands. The permanent spec lives in `DOMAIN.md`
> ("Expenses & finances" + "Warnings"); keep that in sync as each phase ships.

## The model in one paragraph

The old finances were one `budget` + a free-form `Expense` list + a single
`expected_price` per event. The rework replaces that with **typed cost lines**
and **per-user pledges**, surfaced as three numbers:

- **Cost** — bottom-up estimate: confirmed events' cost lines + vacation-level
  cost lines + confirmed stays' `total_cost` (stays fold into the *lodging*
  category). *What the plan will cost.*
- **Cap** — the author/guides' target (today's `budget` column, relabeled).
  *What we want to stay under.*
- **Funds** — sum of what members pledge. *What we've got to spend.*

Decisions locked in:

- Costs split **evenly** (`per_person_share`); no per-person / uneven splits, no
  spend tracking — how people actually settle up is their business.
- A **pledge** is just money added to the pot; it is **not** compared to any one
  person's share (no personal-cap warnings).
- `%` pledges are an **input convenience** that converts to `$` against the Cap
  at entry — not stored as a live percentage.
- Cost lines attach to **activities, places, and the vacation itself** — never to
  stays (a stay is inherently lodging and keeps its single price).
- Categories are a **builtin enum**: transport, food, drinks, lodging, tickets,
  shopping, misc. (Custom types are a possible later add.)
- Event cost lines count toward Cost **only when the event is confirmed**
  (a tourist's pending suggestion never moves the numbers); vacation-level lines
  always count.

## Data model

**`CostLine`** — polymorphic typed money line.
- `costable_type` / `costable_id` — `Event` | `Vacation`
- `category` — integer enum (transport, food, drinks, lodging, tickets, shopping, misc)
- `amount` — decimal(10,2), `>= 0`
- `label` — optional string (e.g. "Museum ticket")

**`Pledge`** — one per user per vacation.
- `vacation_id`, `user_id` (unique together)
- `amount` — decimal(10,2), `>= 0`

## Phases

### Phase 1 — Itemize (cost lines replace `expected_price` + free-form `Expense`) ✅ DONE

- [x] Migration: create `cost_lines`
- [x] Backfill: `events.expected_price` → a `misc` cost line; each `Expense` →
      a vacation-level `misc` cost line (carry `name` into `label`)
- [x] Migration: drop `events.expected_price`; drop the `expenses` table
- [x] `CostLine` model (polymorphic, validations)
- [x] `Event`: `has_many :cost_lines`, nested attributes (allow_destroy),
      `cost_lines_total`
- [x] `Vacation`: `has_many :cost_lines, as: :costable`; rename
      `planned_total` → `cost` and rewrite; drop `events_total`/`expenses_total`
      (keep `stays_total`); `over_budget?` = `cost` vs `budget`
- [x] Delete `Expense`, `ExpensesController`, the `expenses` route
      (also removed the now-orphaned `suggest` Stimulus controller)
- [x] Event form: multi-line cost-line editor (`[category][label][amount][✕]` +
      "Add cost") via a `cost-lines` Stimulus controller + `_cost_line_fields`
- [x] Event show / `_event` / `_segment`: show the line total (+ lines on detail)
- [x] `finances_helper`: donut grouped **by category** (+ stays as lodging)
- [x] `budgets/edit`: drop the expense list; it becomes just the budget field
- [x] Tests: `CostLine`, event totals + confirmed-only rule, `Vacation#cost`,
      rewrite `finances_flow` / `events_flow` / `event_test` / `vacation_test` /
      `vacation_warnings_test` + `events.yml`; system test for the line editor
- [x] DOMAIN.md: rewrite "Expenses & finances"

**Verified green:** 335 unit/integration + 53 system tests, rubocop clean.

### Phase 2 — Fund (pledges, Cost/Cap/Funds, new warnings) ✅ DONE

- [x] Migration: `pledges` (unique `[vacation_id, user_id]`)
- [x] `Pledge` model; `Vacation#funds`, `underfunded?`, `cost_over_funds?`
- [x] Finances tab: **Cost / Cap / Funds** summary (in `finances/_dashboard`)
- [x] Finances tab: pledge list — your editable card + others read-only
      (`finances/_pledges`, mirrors the vision "your card"); `$`/`%` toggle via
      the `pledge` Stimulus controller; `PledgesController` (create=upsert)
- [x] Warnings: **Funds < Cap** + **Cost > Funds** (new `funding` category),
      keep **Cost > Cap**
- [x] Tests: `Pledge` + one-per-user, `funds`/`underfunded?`/`cost_over_funds?`,
      the funding warnings, `pledges_flow` integration, a system test (pledge +
      `%` conversion)
- [x] DOMAIN.md: pledges/Funds + the funding warnings (Warnings section updated)

**Verified green:** 347 unit/integration + 55 system tests, rubocop clean.

**Note for Phase 3:** `PledgesController#require_pledger` already allows preplan
(any participant, not finished), and `finances_tab` anchors to `#funding` in
preplan — so Phase 3 is mostly the preplan tab UI + reusing `finances/_pledges`.

### Phase 3 — Preplan finances (Cap + pledges only)

- [ ] Preplan view: a **Finances** tab with Cap + the pledge list (no Cost/donut)
- [ ] Tests: a member pledges and the author sets the Cap before dates exist
- [ ] DOMAIN.md: note finances (Cap + pledges) is available in preplan

## Verify each phase

`bin/rails test`, `bin/rails test:system`, `bundle exec rubocop` all green before
handing the phase back. Never commit — the maintainer commits between phases.
