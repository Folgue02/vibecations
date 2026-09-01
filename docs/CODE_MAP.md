# Code map

Where things live and which pattern to reach for. Read before adding server-side
behaviour, so you extend the existing structure instead of inventing a parallel one.

Companions: [DOMAIN.md](DOMAIN.md) (what it does) ·
[UI_PATTERNS.md](UI_PATTERNS.md) (front end) ·
[DESIGN_SYSTEM.md](DESIGN_SYSTEM.md) (how it looks).

## Conventions

**Controllers stay thin.** They authorise, call a model or service, and respond.
Authorisation is a `before_action :require_*` guard per action group that
`head :forbidden`s — follow the shape in `EventsController`, don't scatter
inline permission checks through the action.

**Services (`app/services/`) own multi-step or policy-heavy operations** — things
that span several records, run in a transaction, or would bloat a model. Add one
when an operation isn't naturally *one* record's responsibility.

**Concerns (`app/models/concerns/`) own behaviour shared by unrelated models.**
Two models needing the same capability is the trigger; one model isn't.
`app/controllers/concerns/` does the same for controllers — see below.

**Permission questions belong on `Vacation`.** It exposes the vocabulary the rest
of the app asks in — `participant?`, `manages_events?`, `can_add_content?`,
`can_add_members?`, `can_manage_lifecycle?`, `can_appoint_guides?`, `author?`,
`can_add_general_cost?` / `can_edit_general_cost?(user, line)` (the second takes
the record, because a general cost is its author's before it is a manager's).
Never re-derive a role by comparing ids in a view or controller; ask the model,
because most of these consult trip settings and lifecycle state too.

**Every file here carries a header comment explaining itself.** Read it before
changing the file — and keep it true afterwards.

## Services

| Service | Does |
|---|---|
| `CreateVacation` | Creates a trip and invites the chosen friends in one transaction, refusing non-friends so a tampered id list can't leak strangers in. |
| `SystemMessage` | Posts a muted log line into a trip's general channel: `post(vacation, actor, text, subject: nil)`. Reuses the chat machinery but skips mention parsing and notifications. An optional `subject` (a persisted Event or Stay — never a User, which would notify) is appended as a canonical mention marker via `MentionParser.marker_for`, so the line links to what it describes; it reaches `Message#system_subject`, which feeds the same `before_create` hook typed mentions use, so the `MessageReference` exists before the broadcast renders. Pass a subject only when it survives the action — a removal would render a broken chip. Failures are swallowed, subjects it can't link are dropped: logging must never break the action it describes. |
| `Warnings` / `VacationWarnings` | A reusable collector for soft, informational nudges. Subclass `Warnings`, declare checks with a category. Add a check to surface a new nudge. |
| `Geocoding` | Provider-agnostic location search. The app never names a provider; swap it in `config/initializers/geocoding.rb` or inject one in a test. |
| `MentionParser` | Turns typed `@user` / `#event` / `$stay` into canonical `@[user:ID]` markers against a candidate set. |
| `TripGuidance` | The rows behind Home's **"What you can do"** block. Built from a `TripHome` (`TripHome#guidance`), so novelty costs no queries. Every item is capability × novelty, the lists are partitioned by role, capped at `MAX_ITEMS`. Add an item by adding a method to the phase list — and check the model actually permits the verb first: two of the design's items had to be dropped because it doesn't. |
| `TripHome` | The read model behind the trip **Home** panel, in every phase. Handed the collections `load_trip_page` already loaded, it derives the pace chip, cost, funds, the money axis, coverage, suggestions, the preplan standings and who hasn't voted, what's on today and who's arriving, the coverage strip's per-day tracks, and the finished trip's best-loved / photos / totals / per-person days — all **in Ruby**. No widget fetches for itself; its only query is the chat teaser's. |

## Model concerns

| Concern | Gives | Used by |
|---|---|---|
| `Locatable` | `located?`, `coordinates` — geocoded lat/lng | Event, Stay |
| `Reactable` | reactions; the model supplies a `REACTIONS` catalog + its own `reactable?(user)` timing rule | Event, Stay |
| `Votable` | single-choice voting (one vote per user per kind per trip) | DateProposal, Vision |
| `ImageValidatable` | server-side type/size checks — the client cropper is UX only, a request can bypass it | User, Vacation, Stay |

## Controller concerns

| Concern | Gives | Used by |
|---|---|---|
| `TripPage` | `render_overlay(modal)` — answers with a trip-scoped detail/form: a Turbo frame request gets the dialog alone, direct navigation gets the **trip page with that dialog open**. `load_trip_page(vacation)` is the half that fills in every ivar `vacations/show` renders (chat channels, warnings, pledges, and either the preplan proposals or the events/stays/travel plans, with their preloads), and sets `@active_tab` from `?tab=` (`trip_tab_param`, validated against `trip_tabs_for(vacation)` — the panels that exist in that trip's phase, which is preplan's set or the dated set; **no phase adds a panel of its own any more**, so an old `?tab=now` / `?tab=summary` falls back to `home` — default `home`). | `VacationsController` (show + edit), `Events`, `Stays`, `TravelPlans`, `Budgets`, `Pledges`, `GeneralCosts` |

**Opening a dialog server-side: `@modal`.** The layout's `#modal` turbo-frame
renders an overlay when a controller sets a **modal spec**

```ruby
@modal = { title: "Edit event", partial: "events/form", locals: { vacation:, event: } }
```

and an empty frame otherwise. Both paths go through `shared/_modal_slot` →
`shared/_modal`, so there is exactly one dialog implementation for the
Turbo-loaded and the server-rendered case. A detail sheet adds `heading:` and
`footer:` — nested `{ partial:, locals: }` specs the slot renders. Don't set
`@modal` by hand: call `render_overlay`. It **must** be an ivar: with
`render template: "…"`, a `content_for :modal` set inside that template is
silently dropped.

The specs themselves are built by helpers next to the views they name —
`event_sheet_modal`, `event_form_modal`, `event_edit_modal`, their `stay_` twins,
and `FinancesHelper`'s `budget_form_modal` / `pledge_form_modal` — so the title,
the partial and its locals stay next to the markup they describe rather than in
the controller. `TravelPlansController` builds its one spec inline. **Every spec
carries `tab:`**, the panel it belongs to: `render_overlay` uses it both for the
`canonical_path` it writes into the address bar and for `@active_tab`.

**Which panel the trip page opens** is decided server-side and read in the view
through `VacationsHelper#trip_active_tab` / `trip_panel_hidden(name)` /
`trip_tab_active_class(name)`. Any redirect that lands on the trip page should
name its tab (`vacation_path(v, tab: "stays")`); phase transitions deliberately
don't, so they land on Home, and `MembershipsController` uses `redirect_back`
because its roster is a panel on mobile and a rail on desktop. See UI_PATTERNS, *Tabs are a URL parameter*.

**The finances panel** (`app/views/finances/`) is `_tab` → `_planned_cost`,
`_funding`, `_breakdown`, plus `_amount_form` (+ `_amount_form_actions` for the
sheet footer) — one overlay body serving both kinds via a `kind:` local
(`:budget` | `:pledge`). Its edit routes are `edit_vacation_budget_path` and
`new_vacation_pledge_path`; both controllers include `TripPage` and save through
`respond_saved`. `FinancesHelper` also holds `money_figure` (the display-size
amount, split into major/minor units by the **currency's precision**, never by
the string's shape — a JPY thousands separator is not a decimal point),
`finance_meter_pct` (clamped at 100, for bar widths) alongside `finance_pct` (the
same number uncapped, for prose), and `finance_presets` — the one-tap chip
values, all computed server-side, so `amount_preset_controller.js` only writes
what it is handed.

**The Home panel and `TripHome`.** Home's widgets live in
`app/views/vacations/home/`, dispatched by phase from `vacations/_home_cards`:

| Phase | Partials |
|---|---|
| preplan | `_waiting`, `_standing` (or `_first_hour` when nothing has been proposed), `_members`, `_chat` |
| planning | `_attention`, `_money`, `_coverage`, `_suggestions`, `_chat` |
| on course | `_right_now`, `_today`, `_travel`, `_tonight`, `_chat` |
| finished | `_final_money`, `_best_loved`, `_photos`, `_totals`, `_who_came` |

`_chat` (every phase but finished) and `_guidance` (every phase) close the grid.
**`_guidance` is the one Home partial that renders when it has nothing** — see
TripGuidance and DOMAIN. Its one fact that isn't in a loaded collection is
"has this reader ever posted in the trip's chat", which `load_trip_page`
resolves with a single `exists?` **in the preplan branch only** (the one phase
whose guidance asks) and hands to `TripHome` as `chat_posted:`. Its dismiss
button and the Appearance page's switch both post to
`SettingsController#update_tips` (`PATCH /settings/tips`), which answers with
`redirect_back` because it serves two very different callers.

Each carries a `data-home-card` name, which is what the tests select on. They read
**only** from `@trip_home` — a `TripHome` built in `load_trip_page` from the
already-loaded events, stays, pledges, travel plans, preplan proposals, warnings
and the roster (`@memberships` / `@participants`, loaded once there because
`Vacation#participants` and `#role_of` query on every call). That matters because Home's
panel **ships in the HTML on every tab** (the tabs controller only unhides it),
so its cost is paid on every trip page render; `Vacation#cost` / `#funds` ask
the database on every call, which is why `TripHome` re-derives them instead.
Two tests hold the line: `test/services/trip_home_test.rb` (the object answers
every widget's question with zero queries) and
`test/integration/trip_home_queries_test.rb` (a page-level ceiling, plus "twice
the itinerary, same count"). **Add a widget by adding a question to `TripHome`,
not a query to a partial.**

**The coverage strip** (`vacations/_coverage_strip` + `vacations/_coverage_day`,
driven by `coverage_controller.js`) is rendered twice from the same `TripHome`:
inside Home's `_coverage` card and above the Events tab's itinerary in
`vacations/show`. The call sites differ only in two locals — `scope` (keeps the
panel's id unique on a page that holds both) and `frame` (`"modal"` on Events,
where a sheet over the itinerary is the pattern; nil on Home, where a full
navigation is what lands you on the Events tab with the sheet open). Its per-day
data is `TripHome#coverage_days`, built from **one** pass over the loaded stays
and **one** over the loaded events — never a loop over days × items — plus
`#coverage_density` / `#coverage_columns` / `#coverage_months` for the layout and
`VacationsHelper#coverage_day_summary` for a column's accessible name.

Every card links into its tab through **`VacationsHelper#trip_tab_link_to`**,
which writes the real `?tab=` URL *and* the `tabs#select` action — so a copied
link works and a plain click switches panel without a round trip.
`WarningsHelper::WARNING_CATEGORIES` carries a `tab:` per category, which is how
each "Needs attention" row knows where its fix lives. Two wording helpers sit
beside `trip_tab_link_to` in `VacationsHelper`: **`home_name_list`** (a few names
then "and N more") and **`home_vote_line`** (how a preplan field stands, tie
included).

## The model graph's non-obvious bits

- **Participants ≠ members.** *Members* are `Membership` rows (pending or
  accepted); *participants* are the author **plus accepted members**. Use
  `Vacation#participants` for a query and **`#participant_list`** when rendering a
  list (it builds from loaded associations — see the preload note in UI_PATTERNS).
- **A `MessageReference` remembers a `label`** — the target's name when the
  reference was made. It's a snapshot, never a mirror: `MessagesHelper` reads it
  *only* when the polymorphic target is gone (there's no foreign key), so a live
  target always renders its own current name. Nullable, so pre-existing rows need
  no backfill; they render "unknown". Set it wherever you create a reference —
  `MentionParser` carries it on every ref hash it returns.
- **Conversations** are trip channels (`general`, `thread`) *and* direct messages,
  in one model. Unread state is `ConversationRead` (a per-user, monotonic read
  pointer), not a flag on the message.
- **Events are self-nesting.** A place is an `Event` with `kind: :place`;
  activities hang off it via `parent_id`. A confirmed activity can't live inside
  an unapproved place — see `EventsController#create`.
- **Suggestions are a status, not a model.** Events and stays are `suggested` or
  `confirmed`; tourists create the former, guides approve.
- **Cost lives in `CostLine`s** on events, not a single price column; `Stay` has
  its own price (flat or per-night).

## Front-end layout

- **`public/emoji.json` is generated, not hand-written.** `bin/rails emoji:build`
  rebuilds it from the official Unicode `emoji-test.txt` (names, groups, CLDR
  order); run it when a new Unicode version lands. The output is committed, so
  nothing fetches anything at boot or at runtime, and the picker needs no
  third-party dependency. The browser fetches it once on first open and the
  promise is cached on the controller class, so a second field costs nothing.
- **`Geocoding` covers both directions.** `search` (typing) and `reverse` (what is
  at a point) are both on `Base`, so a new provider implements two methods and
  nothing else in the app changes. `Stub` answers both deterministically, so tests
  never touch the network.
- **Location fields find their siblings through the DOM**, not through Stimulus
  outlets: two fields on one form share the *same* controller identifier, which is
  what outlets cannot express. `closeSiblings` and `siblingPin` both walk
  `form.querySelectorAll(".location-field")`.
- **`app/views/maps/_location_field.html.erb`** is the only location input in the
  app — activity/place, stay and both travel legs render it. Its controller
  (`location_autocomplete_controller`) owns search, the map picker and the four
  states. Forms vary only the label, the panel height and where the map opens;
  everything else is fixed, or the same field means different things in different
  places.
- **Clustering is hand-rolled in `map_controller.js`**, not `leaflet.markercluster`.
  The plugin's value is quadtree performance at thousands of markers and a trip
  has tens; its costs are real (UMD expecting a global `L` against our ES-module
  Leaflet, and stock CSS with hardcoded colours that would fight seven themes).
  `#draw` owns what is on the map — `showOnly` only records what *may* be shown,
  because hiding one pin changes how the rest group. Anything that moves the
  projection (zoom, the initial fit) has to call `#draw` again.
- **`TripHome#strip_days`** is the calendar spine both day strips lay out from —
  the Map tab's scrubber and the Events coverage strip. It carries the facts
  neither component owns (weekday, weekend, month start, today, `anchor?`), and
  `#coverage_days` is that spine plus the coverage payload. Add a calendar fact
  here, not in a view, or the two strips will disagree. `#strip_months` gives
  month runs in strip columns; `#coverage_months` gives them in the coverage
  grid's columns, which differ because that strip opens spacer tracks between
  weeks.
- **`TripHome#map_points`** is the one place the Map tab's intervals are derived.
  Every kind is reduced to one `[from, to]` window so the date filter can ask a
  single question of all four. It lives here, not in a map service, because an
  activity's end comes from `event_end` — the same contextual rule Home uses — and
  a second copy of that rule would let the map disagree with the itinerary.
  `MapsHelper#trip_map_marker` / `#trip_map_days` turn those points into the
  payload, in **epoch milliseconds** (`map_millis` — read its comment before
  touching it).
- `app/helpers/` — one per area (`events_`, `stays_`, `finances_`, `maps_`,
  `messages_`, `reactions_`, `travel_plans_`, `vacations_`, `warnings_`, `forms_`) plus `application_helper`,
  which holds the **`ICONS` map** (add icons there, never inline `<svg>` in a view).
- `app/javascript/controllers/` — Stimulus, auto-registered by
  `eagerLoadControllersFrom`. Just add `name_controller.js`; no registration step.
- **`BroadcastsTripRefresh`** (a model concern) is how a trip page stays live:
  `after_commit`, the record tells its trip's stream to refresh, and every
  browser on that trip re-fetches its own page and morphs it. Include it and give
  it a `vacation`; records that hang off another one (a cost line, a reaction, a
  message) override `broadcast_trip`. `app/javascript/live_refresh.js` holds an
  incoming refresh while a `<dialog>` is open or the tab is in the background.
  Two services shape what actually goes out: **`TripRefresh`** collapses a burst
  into one immediate update plus one catch-up (leading *and* trailing — dropping
  the trailing one is how a page ends up stuck on an old state), and
  **`ChatBadges`** replaces the whole-page refresh for chat messages with each
  reader's own unread counts.
  Because that page now renders far more often, `trip_page_queries_test` guards
  its cost: the query count must not grow with the number of items on the trip.
- Two controllers cooperate on the **activity form**: `place_select` owns the
  "Part of a place" listbox and writes both the id and the chosen place's
  scheduling window onto one hidden input; `event_form` reads that input to clamp
  the activity's date and time. They talk through a `place-select:change` event on
  the input, so neither knows the other's markup.

## Tests

- Fixtures give a small cast reused everywhere: users **alice** (author of
  *beach*), **bob** (guide on *beach*), **carol** (unaffiliated), and vacations
  **beach** (planning, dated) and **mountains**. Alice is *not* a participant of
  mountains — handy for permission tests, and a trap if you assume access.
- `test/integration/` for request flows (they exercise the non-Turbo path),
  `test/system/` for anything JS-driven. See the testing notes in
  [../CLAUDE.md](../CLAUDE.md).
