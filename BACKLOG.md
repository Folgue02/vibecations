# Backlog — planned work

A lightweight kanban of work we've agreed on but deferred. Move cards down the
board as they progress; when something ships, describe the *intended behaviour*
in [`DOMAIN.md`](DOMAIN.md) and drop the card here.

Columns: **Backlog** (agreed, not scheduled) → **Todo** (next up) → **Doing**
(in progress) → **Done** (shipped, kept briefly for reference).

---

## Backlog

### Finances rework (big)
The current budget model is a naive equal split of *planned* amounts and can't
represent how groups actually spend. To revisit as one coherent effort:

- **Per-event / per-stay attendance** — who is actually on each item, so cost is
  shared among participants of that item, not the whole group.
- **Fair split** — replace `per_person_share = total ÷ people` with a split that
  respects attendance (and, later, uneven shares).
- **Actual spend logging** — record what was really spent, not only what was
  planned, and reconcile "planned vs actual" (e.g. in the Summary tab).
- **Currency** — trips (and/or individual amounts) carry a currency; no more
  implicit single-currency assumption.

> Until this lands, **suggested** events/stays are simply excluded from the
> planned totals (see the suggestions feature); no other finance change is made.

### Time zones (medium)
Interpret itinerary times in the **trip's** zone, not the server's/viewer's.

- Add an IANA `time_zone` to `Vacation` (picked on the form; backfill existing).
- Compose/display event & stay times via the trip's zone.
- Evaluate lifecycle "today"/"now" (`start_due?`, `finish_due?`, on-course
  future-only, `reactable?`) in the trip's zone.
- Keep wall-clock times (chat timestamps, "sent 2m ago") in the *viewer's* zone —
  they're a different notion of time from itinerary times.
- One zone per trip covers ~90%; per-event zones (multi-city legs) are a later
  extension.

### Notifications consolidation (small, someday)
Attention signals are spreading across four places (bell, Messages icon, trip
Chat tab, trip header warnings). Consider a unified inbox eventually.

## Todo

_(empty)_

## Doing

_(empty)_

## Done

_(empty)_
