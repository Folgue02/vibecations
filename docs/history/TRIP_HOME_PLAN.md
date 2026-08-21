# Trip Home — plan

> **History.** All four stages have shipped. What the page *does* now lives in
> [`../DOMAIN.md`](../DOMAIN.md) and how it's built in
> [`../CODE_MAP.md`](../CODE_MAP.md) / [`../DESIGN_SYSTEM.md`](../DESIGN_SYSTEM.md);
> this is the plan that got us there, kept for the decisions and the things
> deliberately cut. **Not current truth.**

## Why

The full-bleed hero banner sits on top of **every** trip tab — 320px on a phone,
448px on desktop — so switching tabs means scrolling past the same photo every
time. Scrolled into Events on mobile there is then *nothing* on screen naming the
trip you are in.

Fixing that needs somewhere for the hero to live, which is the opening for a
thing the app lacks: a page that states what's going on with the trip and points
people at what they can do next.

## Decisions — settled, don't relitigate

- **Home replaces the existing `Now` (on course) and `Summary` (finished) tabs.**
  It exists in all four phases.
- **The hero lives only on Home.** Every other tab gets a compact trip bar: a
  sticky pill on mobile (photo, name, phase dot, an explicit "Home" chip), and the
  sidebar's `TRIP / <name>` block on desktop.
- **The trip bar is the only route to Home.** Home takes no mobile tab slot — the
  bottom bar keeps its current five.
- **Home shows, tabs do.** Every widget links into the tab that owns it. No
  editing happens on Home; editing lives in sheets/modals as everywhere else.
  **Two sanctioned exceptions**, both trip-level acts that no tab owns: the
  **phase cards** (start/finish/reopen), and the hero's **"Add a cover photo"**
  chip, which is author-only and appears only while there's no banner. *(Stage 4
  added a third: the guidance block's "Hide tips" control, on the same grounds —
  no tab owns a user preference.)*
- **Landing:** opening a trip lands on Home. A deep link to a tab or an item lands
  on that tab, never redirected.
- **Countdown and "day 5 of 8" are a chip in the hero**, not their own cards.
- **Money on Home is one bar**: the target is the axis, plan cost is the fill,
  pledge and target are marks. The axis grows to whichever of the three is
  largest, so an overshooting plan pushes the target mark inward instead of
  pinning at the end. One figure, linking to Finances — the breakdown stays there.
- **Guidance ("What you can do") is partitioned by role**, not stacked: an
  organiser sees different verbs, not a superset. Max three rows.
- Guidance items appear only when **capability × novelty**: you're allowed to do
  it *and* you haven't yet. They drop off as you act, so the block empties itself.
  It's dismissible, stored per user across all trips, restorable from settings.
- **Dismissing hides tuition only.** Operational content ("Carol arrives
  tomorrow") is never inside the dismissible block.
- **Warnings keep categories; no severity levels.** The "Needs attention" card
  groups by the existing category, and severity is not being introduced.
- **Coverage strip appears on both Home and Events.**
- **Only the guidance differs between a tourist and an organiser.** Nothing else
  on Home changes by role.
- **The phase controls are an exception to "Home shows, tabs do".** (Two more
  were sanctioned later — see the "sanctioned exceptions" note above: the hero's
  author-only "Add a cover photo" chip, and the guidance block's Hide-tips
  control.) The
  preplan "Start planning" card and the lifecycle prompts (start / finish /
  back to planning / reopen) live on Home and nowhere else: changing phase is a
  trip-level act and no tab owns it. They render from
  `vacations/_phase_cards`. Don't "correct" them into a tab, and don't take them
  as licence for other actions on Home.

## Stages

Tackle in order. Each is a separate task with its own verification pass.

### 1. Trip bar + hero relocation — ✅ shipped

Hero out of every tab. Sticky compact trip bar on mobile (photo · name · phase
dot · Home chip); the desktop sidebar's trip block becomes the same control, with
an active state when you're on Home. Nothing else moves.

Independent of everything below, and it fixes the original complaint on its own.

**Done when:** no tab but Home renders the hero; trip identity survives any scroll
depth at 390px; the bar is a real link with a visible pressed state; long trip
names and missing photos both look right.

Landed as: a `home` panel wrapping the hero and the phase cards, the
`.trip-bar` / `.trip-block` controls, and the open panel moving into a `?tab=`
parameter the server reads (`TripPage#trip_tab_param`) — a fragment cannot
survive the redirect that follows a write, so it could not carry this. Every
trip-scoped redirect names the tab that owns its action; `tabs_controller` is
left with switching and `#name` deep links. Home takes no nav row and no
bottom-bar slot, as decided.

### 2. Home shell + phase blocks — ✅ shipped (2a + 2b)

The page itself: hero (with the countdown/progress chip), the grid, and the
per-phase widgets below. Absorbs and deletes `Now` and `Summary`.

**Load the trip's data once** into a single object the widgets read from. Home
touches events, stays, travel, pledges, reactions and messages on one screen; the
Finances panel alone measures 112 queries, and a widget-fetches-its-own-data build
would multiply that. Retrofitting this later costs far more than building it now.

Widgets per phase (five or so visible; sparse variants are a first-class state):

| Phase | Widgets |
|---|---|
| **Preplan** | Waiting on (who hasn't voted) · Where it stands (date + vision front-runners with margins) · Members · Chat teaser · Guidance |
| **Planning** | Needs attention (warnings) · Money · Plan coverage · Suggestions waiting (organiser) / your suggestions (member) · Chat teaser · Guidance |
| **On course** | Right now · Today · Arrivals & departures · Tonight's stay · Chat teaser · Guidance |
| **Finished** | Planned total (never "spent") · Best loved · Photo mosaic · Trip totals · Who came · Guidance |

**Done when:** all four phases render, each with a full and a nearly-empty variant
(no photo, no budget, two members, nothing scheduled); a trip in its first hour
does not look broken.

**2a (shell + planning) — ✅ shipped.** The single data object is **`TripHome`**
(`app/services/trip_home.rb`), a read model built in `TripPage#load_trip_page`
from the collections it has already loaded — the widgets ask *it*, never the
database. It sits in `app/services/` beside `VacationWarnings`, the closest
precedent, rather than in a new directory; it is built **eagerly** on every trip
page render, because Home's panel ships in the HTML on every tab. Cost is pinned
by two tests (`test/services/trip_home_test.rb`,
`test/integration/trip_home_queries_test.rb`).

The layout is `.home-grid` (six columns / one, wide + `.home-half`, dense
packing) holding the hero's new pace chip and the five planning cards. The money
bar **composes** the existing `.meter` family and adds only `.axis-mark` — the
meter could not express marks, but it did not need bending to hold the track.
The Plan coverage card renders its label, summary and link with a marked slot
where stage 3's strip goes.

**2b (the other three phases) — ✅ shipped.** `_home_cards` now dispatches by
phase; the widgets are listed in [CODE_MAP](../CODE_MAP.md). `Now` and `Summary`
are gone — their panels, nav rows, bottom-bar entries and `TripPage::TABS`
entries — and an old `?tab=now` / `?tab=summary` link falls back to Home, which
is where their content went. The pace chip gained the on-course wording the
decisions above call for ("Day 3 of 8").

Three rules the cards follow beyond "absent, not empty":

- **The finished money card never says "spent".** It is headed *Planned total*
  and carries the old Summary panel's caveat verbatim. The app tracks what a
  trip is planned to cost and has no idea what was spent; the label is the
  honesty, so don't retitle it.
- **Two cards deliberately render when empty**, both on course: **Today** (a
  free day is the answer to the question you opened Home to ask) and **Tonight**
  (nothing booked takes the warning tone, because it's the most important thing
  on the screen). Everything else is absent when it has nothing to say.
- **Nobody is told to do something they can't**: the "no stay tonight" card only
  adds "Open Stays to add one" for someone who may add content.

Open calls made here, for the record: **best loved** ranks by net balance
(positives minus negatives), tie-broken by positive count then by what happened
first, and names a remaining tie rather than hiding it; it covers itinerary
items, not stays, which get the mosaic. **Right now and Today are two cards** —
Right now simply isn't there when nothing is underway.

Stage 4's guidance block had no slot on the page at this point — deliberately
not stubbed; it landed last, closing the grid in every phase.

### 3. Coverage strip — ✅ shipped

Two stacked tracks per day — a thin night bar and a taller activity block.
Presence is filled, absence is a dashed hole, so a gap is a shape before it is a
sentence. Three densities: ~8 days (day numbers), ~14 (labels survive, gaps
narrow), 60 (day numbers drop, weeks get air, month rule beneath).

Desktop hovers a segment to reveal the day. **Touch has no hover:** tapping
*selects* a day and opens its contents in a panel below, which is what makes
several activities per day reachable. Selection persists.

Goes on Home **and** Events.

Landed as **one** partial (`vacations/_coverage_strip` + `_coverage_day`)
rendered twice off the same `TripHome`, differing only in `scope` (id uniqueness)
and `frame` (Events opens an item's sheet in place; Home navigates, which lands
on the Events tab with the sheet open). Hover and selection are **one** Stimulus
controller: pure CSS hover would have meant a second copy of every day's markup,
and the pop has to be measured and clamped into the card anyway — so it is a
`cloneNode` of the panel's own row, kept `inert` and `aria-hidden`.

Three calls made here, for the record:

- **The Plan coverage card stops being a link.** A strip of selectable days
  cannot live inside an anchor, so the whole-surface link became a `<div>` with
  an explicit "Open Stays" chip in its header, and `.home-card`'s hover lift is
  now scoped to `a.home-card`. It is the only Home card like this.
- **The activity track counts what `empty_days` counts** — any confirmed, dated
  item, places included — rather than activities only. The strip sits directly
  under the sentence that number produces; the two disagreeing would be worse
  than a place occupying every day it spans.
- **Density thresholds landed where the design put them** (≤12 / 13–20 / ≥21),
  measured at 390px: twelve columns still carry a readable day number, twenty do
  with tighter gaps, and past that they can't. Below `sm` the dense strip also
  drops its dots — a 2px dot in a 4px column is noise, not a count.

Not in the design and added anyway: the strip is a `role="toolbar"` with a
**roving tabindex**, because sixty columns rendered twice would otherwise be a
hundred and twenty tab stops. Arrow keys walk it, Enter selects, and each column's
`aria-label` states the whole day, since the drawing says nothing to a screen
reader.

### 4. Guidance service + settings — ✅ shipped

The items, the capability × novelty rules, the dismissal preference on `User`,
and the settings toggle to restore it.

Novelty is derived from existing tables — has this person ever proposed, voted,
posted, suggested, reacted, shared travel. **No new tracking was needed.**

Landed as **`TripGuidance`** (`app/services/trip_guidance.rb`), built from the
`TripHome` (`TripHome#guidance`) so novelty costs no queries, and rendered by
`vacations/home/_guidance` last in every phase. Capability goes to `Vacation`,
which is the authority, and is memoised per question — `Vacation#role_of`
queries for anyone who isn't the author, so asking it once per render rather
than once per item is the whole difference.

Four calls made here, for the record:

- **The finished-phase item is gone, for the same reason the reaction one was.**
  The design's *"add your photos from the trip"* can't be done: photos hang off a
  `Stay`, and `Stay#editable_by?` runs through `Vacation#manages_events?` →
  `#itinerary_editable?` → `#editable?`, which is false once a trip is finished.
  Nobody may add a photo to a finished trip, so nobody is told to. A finished
  trip therefore always reads **"You're all set."** — a fair thing to say about a
  trip that is over, and the block's copy names that case explicitly rather than
  promising more later. *If this is ever wanted, it needs a model change (photos
  allowed after the trip), not a guidance change.*
- **"Possible but pointless" counts as no capability.** "Suggest a place to
  stay" is absent once every night is covered, and "react to the activities"
  absent while there is nothing confirmed to react to. Both would otherwise be
  rows that can't be cleared by doing anything.
- **The dismiss control is the third exception to "Home shows, tabs do"**, and
  it is justified rather than avoided: it is a *user* preference, and no tab
  owns one — the same argument the phase cards make for a trip-level act. It
  posts to `SettingsController#update_tips`, the same action the Appearance
  page's switch uses, which is why that action answers with `redirect_back`.
- **A dismissed block still leaves one quiet line**, but only while it is
  actually hiding something. A permanent notice about a thing you switched off
  is exactly the noise you switched off.

One row is a special case: **"invite the rest of the group"**. Its tab is
`members`, which is itself `lg:hidden` (the desktop rail shows the roster), and
`tabs_controller` heals a link naming it straight back to Home — so above `lg` it
cannot be a link. It was briefly hidden there outright; that was reverted before
shipping, because it made the block's *content* depend on viewport width (nothing
else on Home does) and left a desktop reader never told about inviting at all.
**Shipped:** the row renders at every width, loses its link above `lg`, and gains
a hint naming the control that is on screen (the rail's "Add").

## Rules this work had to invent

The design didn't settle these and the code had to answer them. Recorded so they
aren't quietly re-decided:

- **An open-ended activity is bounded.** The app never asks for a duration, so
  one has to be assumed — but not end-of-day: "Right now" is the loudest card on
  the page and would go on claiming a 15:00 item was underway at 22:00. It runs
  until the next scheduled item starts, or for `TripHome::OPEN_ENDED_RUN`
  (3 hours) if nothing follows it.
- **"Today" is the whole day, not the rest of it** — what has already happened
  stays listed. The exception is something that began *yesterday* and ran past
  midnight: while it runs it heads the list, timed "until <end>"; once it is over
  it drops off, because printing its start time reads as tonight.
- **Sharing either travel leg counts.** An arrival with no departure runs to the
  trip's end; a departure with no arrival from the trip's start. Only someone who
  shared neither is blank.

## Constraints discovered in the code

Facts a designer can't infer, verified against the models:

- **`VacationWarnings#all` returns `[]` during preplan** by design. Preplan's Home
  has no "needs attention" card at all — that's correct, not a bug.
- **Reactions can be switched off per trip** (`reactions_enabled?`), and
  `Event#reactable?` / `Stay#reactable?` also return false once the trip is
  finished. Guidance must respect both: no "react to…" item on a trip with
  reactions off, and none at all in the finished phase.
- **`CostLine` hangs off an Event or the Vacation — never a Stay**, which carries
  its own `price` / `per_day`. This is why there is no per-day cost figure.
- **Pledges are cleaned up when a membership is destroyed**, so Funds never counts
  someone who isn't on the trip.
- **`Vote` is single-choice per user per proposal *kind* per trip**, so "who hasn't
  voted" is participants minus voters, per kind.
- Per-person days in "Who came" come from shared travel plans and are **blank for
  anyone who never shared one** — accepted.

## Out of scope — deliberately

Don't add these back; each was considered and cut.

- **Reacting to a finished trip.** The design proposed it; the model forbids it and
  we're keeping that. *Possible future:* reactions on events plus a rating once the
  trip is over — a separate feature, not this one.
- **"Since your last visit"** — would need per-member last-seen tracking. Dropped.
  "Recently added" (latest, not new-to-you) was also cut as redundant with chat.
- **Check-in / RSVP.** Doesn't exist; not being built here.
- **A per-day cost figure.** Undefined while lodging is priced separately.
- **A "get directions" link.** No map integration; the old plan for it is stale and
  names deleted files.
- **Severity levels on warnings.**
- **Recently added · Next up · Travel readiness** — better answered by chat,
  coverage and a guidance item respectively.
- **Reactions and photos as planning-phase widgets** — reactions belong in
  guidance, photos earn a mosaic only in the finished phase.
- **Named-but-uninvited people.** The design's "two people you named haven't been
  sent a link" describes a concept the app doesn't have; invitations go to friends
  and are pending or accepted.
- **"Add your photos from the trip" as a finished-phase guidance item.** The
  models forbid it — see stage 4. *Possible future:* allowing photos (and a
  rating) to be added after a trip ends, which is a lifecycle change, not a
  guidance one.

## Open

Nothing blocking. Settled since: **Travel stays in the Finished tab set** — the
design dropped it, but removing a tab from a finished trip hides data people
already entered, and Home's "Who came" summarises travel rather than replacing
it.
