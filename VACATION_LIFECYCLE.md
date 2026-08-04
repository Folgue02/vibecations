# Vacation lifecycle: Planning → On course → Finished

A vacation moves through three states. Transitions are **author-only** and
**manual** — dates never flip the state automatically, and they never *gate* a
transition either; they only decide how insistently the trip page prompts.

| State | When | What changes |
|---|---|---|
| **Planning** (default) | Before the trip starts | Current view + members can react to events freely |
| **On course** | Author starts it (anytime; prompted on/after `start_date`) | Adds a "Now" tab; reactions allowed only on events that haven't happened |
| **Finished** | Author finishes it (anytime; prompted after `end_date`) | Everything read-only; adds a "Summary" tab |

## Transition rules

- `planning → on_course` — author only, **available anytime** while planning (early starts allowed).
- `on_course → planning` — author only, anytime (revert).
- `on_course → finished` — author only, **available anytime** while on course (early finishes allowed).
- `finished → on_course` — author only, anytime (**reopen**). A finished trip's date range is locked; reopening is how the author changes dates or the plan again.

### Prompt emphasis (dates inform, never block)

- `start_due?` — `planning` and `Date.current >= start_date`. The start prompt turns primary ("ready to begin?"); otherwise it's a quiet "Start early".
- `finish_due?` — `on_course` and `Date.current > end_date` (never for open-ended trips). The finish prompt turns primary ("wrap it up?"); otherwise it's a quiet optional "Finish trip".

## Cross-cutting rules

- **Editing lock:** in `finished`, events/stays/expenses/finances are read-only (buttons hidden + controllers enforce).
- **On-course future-only events:** while `on_course`, a **newly created** event must start in the future (timed: `starts_at > now`; all-day: date `>= today`). Existing events stay editable.
- **Money is *planned*, not actual** — the Summary reuses `planned_total`. Spend-logging may replace this later.
- **Author prompts** are contextual banners on the vacation show page, not the notification bell.

## Assumptions (waved through unless changed)

1. Transitions are always available in-state; `start_date`/`end_date` only drive prompt emphasis, not permission (early starts and early finishes are allowed).
2. In on-course, unscheduled (no-time) events remain reactable (treated as not-yet-happened).
3. Each user holds **one** reaction per event (positive or negative, not both). Card shows per-polarity user counts + avatars (max 4 + `[+N]`); the picker lives in a modal.

---

## Phases

### Phase 1 — State foundation
- Migration: `status:integer default 0 not null`; backfill existing rows to `planning`.
- `Vacation`: `enum :status`, guards `can_start?` / `can_finish?` / `can_revert_to_planning?`, `editable?`.
- Header status badge.
- Tests: enum defaults, guard matrices, backfill.

### Phase 2 — Transitions, author prompts & editing lock
- Author-only member actions: `start`, `finish`, `revert_to_planning` (guard-checked, `redirect_back`).
- Show-page banners: start prompt / on-course indicator + revert / finish prompt.
- Editing lock when `finished` (gate `manages_events?` etc. with `editable?`; hide buttons).
- On-course future-only-event validation.
- Tests: endpoints (authorized/forbidden), lock, future validation.

### Phase 3 — Finished "Summary" tab
- Tab visible only when `finished?`.
- Days; Activities & Places counts (by `kind`); Stays; Planned total + per-person + budget comparison.
- Handle open-ended trips (day span from events).
- Tests: summary numbers, open-ended handling.

### Phase 4 — On-course "Now" tab
- Tab visible only when `on_course?`.
- Scope: ongoing event(s) + all events occurring today or tomorrow (incl. all-day). Reuse timeline partial/helpers.
- Tests: ongoing detection, today/tomorrow window incl. all-day, exclusions.

### Phase 5 — Event reactions (voting)
- Reactions catalog constant (key/label/emoji/polarity). Positive: Fun, Relaxing, Entertaining… Negative: Boring, Hard, Repetitive, Bad… (final lists TBD).
- `EventReaction` model: `belongs_to :event, :user`, `reaction:string`, unique `(event_id, user_id)` — one reaction per user per event.
- `event.reactable?(user, now)`: finished → false; planning → all; on_course → future/unscheduled only; any participant may react.
- Card: 👍 user-count + ≤4 avatars + `[+N]`, same for 👎, plus a React button opening a modal picker (positive / negative sets).
- Setting/switching/removing a reaction via Turbo Stream replacing the single event card (no reload); picking the current reaction again removes it.
- Tests: uniqueness, multi-select, `reactable?` matrix, Turbo Stream, avatar overflow.
