# UI patterns & gotchas

How the front end is wired, and the traps that have already bitten us. Every
item in *Gotchas* cost real debugging time — read it before writing Turbo,
Stimulus or CSS.

See also: [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md) (what it looks like),
[DOMAIN.md](DOMAIN.md) (what it does).

## Forms open as modals / bottom-sheets

New/edit forms load into a Turbo frame and render as a **dialog on desktop**, a
**slide-up sheet on mobile** — over the page you came from.

The pieces:

- `app/views/shared/_modal.html.erb` — wraps content in the `#modal` frame + a
  `<dialog class="form-modal">` with a mobile drag handle, a sticky header, a
  scrolling body, and an optional pinned footer. Two optional locals, both used
  only by the detail sheet: `heading` (markup replacing the plain title — see
  `shared/_sheet_heading`) and `footer` (an action row rendered *outside* the
  scrolling body).
- `app/javascript/controllers/modal_controller.js` — auto-opens, animates,
  and **clears the frame on close** so the form can be reopened.
- `#modal` turbo-frame lives in the layout.

**A trip-scoped form is never a page.** Its controller answers with
`TripPage#render_overlay`, which branches on `turbo_frame_request?`:

```ruby
def edit
  render_overlay helpers.event_edit_modal(@event)   # { title:, partial:, locals: }
end
```

- **Click-through** (the request carries a Turbo-Frame header) gets just the
  dialog — `shared/overlay`, one partial, cheap. Triggers opt in with
  `data: { turbo_frame: "modal" }`.
- **Direct navigation** gets `vacations/show` with the spec in `@modal`, so the
  dialog opens over the trip page. It **must** be the ivar: a `content_for` set
  inside a template rendered via `render template:` is silently dropped.

`shared/_modal_slot` turns a spec into a dialog for both paths, so there is one
dialog implementation. `heading`/`footer` (the detail sheet's identity block and
action row) are nested `{ partial:, locals: }` specs, rendered by the slot.

The deep-linked render also carries `canonical_path`, which the `canonical-url`
controller writes into the address bar. Without it the URL still says
`/events/5/edit`, and Turbo's post-save page refresh re-fetches *that* — the
overlay springs straight back open.

Pages **outside** a trip — a new vacation, settings, Devise — are ordinary pages
with breadcrumbs; they never open in the frame, so they don't branch at all. The
one remaining view-level `turbo_frame_request?` branch is
`conversations/show` (see *Frames beyond modals* below).

On success the controller calls `ApplicationController#respond_saved`, which
closes the modal and morph-refreshes the page — or falls back to a plain
redirect for non-frame requests.

## Frames beyond modals: keeping the shell

The same `turbo_frame_request?` trick renders a page *inside* another page's
layout. Opening a trip conversation loads it into the trip page's `#chat` frame,
so the sidebar, trip bar and member rail never unload; opening the same URL directly
still renders the standalone conversation page.

Reach for this whenever "this shouldn't have navigated away" — extract the shared
body into a partial, branch on the frame request, and give the in-frame version a
"back" link that targets the same frame.

### Detail views use the same frame

Event and stay **detail** views ride the same `#modal` frame: the card title
carries `data-turbo-frame="modal"`, and `show` answers with `render_overlay`, so
`/events/:id` is a sheet over the trip page however you arrive at it. The body is
`events/_detail_compact` / `stays/_detail_compact`.

Two things follow from having exactly **one** frame:

- **Edit inside the sheet replaces it, it doesn't stack.** The edit link targets
  the same `#modal` frame, so Turbo swaps the whole dialog out; removing an open
  `<dialog>` from the DOM pops it off the top layer, and the incoming controller
  `showModal()`s the new one. There is always exactly one `<dialog open>` — and
  no navigation stack, so closing the edit form closes the sheet outright rather
  than stepping back to the detail.
- **The sheet never nests a dialog — but it isn't a reduced view either.** It
  keeps every *capability* an item has (it just drops placeholders for data that
  isn't there) and re-expresses the three pieces that would otherwise open a
  dialog:
  - **Photos** — `stays/_photo_pane` + `sheet_gallery_controller` swap the
    sheet's *body* (detail pane hidden, photo pane shown). This replaced a
    lightbox dialog, which no longer exists. While the pane is up the controller stamps
    `[data-sheet-pane="photo"]` on the dialog, and CSS hides `.form-sheet-foot`
    off that — one attribute on a node the controller already holds
    (`this.dialog`), rather than a second cross-element selector. The pane's own
    "Back to details" is the only way back — the header keeps just its close
    control, so the two never compete. Esc in the pane steps back
    (`preventDefault` on the keydown suppresses the dialog's close request).
  - **Map + directions** — `maps/_location_disclosure` makes the location line
    itself the toggle (the shared `disclosure` controller, rendered collapsed:
    `hidden` body, `aria-expanded="false"`, un-rotated chevron), revealing the
    Leaflet map with `maps/_directions_buttons` (extracted from
    `maps/_directions_modal`, so both render the same row) beneath it — all of it
    inside the sheet's `.facts-card`, so expanding grows the card rather than
    breaking out of it. Collapsed by default: an always-open map made the sheet
    far too tall on a phone.
  - **Reactions** — `reactions/_sheet_row` collapses them to one line (the picked
    reactions with their tallies, or "No reactions yet") plus a **React** button
    that expands `reactions/_picker` in place via the shared `disclosure`
    controller — the shared `reactions/_chips` with `layout: "columns"`, no
    dialog. Each column carries a `.polarity-dot` + small-caps header, so the
    pairing reads as positive-vs-negative rather than arbitrary. `reactions/toggle.turbo_stream` targets **two** ids: the card, and
    `sheet_reactions_id(reactable)` — absent, hence a no-op, anywhere the sheet
    isn't open. It re-renders the row with `open: true`, because the only way to
    reach it is from the picker, which should not snap shut under your finger.

  The sheet lives in `events/_detail_compact`, `stays/_detail_compact`, and
  `_detail_actions` for the footer. Identity (tinted
  tile + name + small-caps kind line, `shared/_sheet_heading`) goes to the
  modal's `heading` local, the actions to its `footer`, and "Added by …" to a
  footnote at the foot of the body (`shared/_sheet_footnote`). The body reads
  status → facts → notes → reactions → provenance, and **renders nothing at all**
  for data it doesn't have.

  `button_to`s inside a sheet (Approve/Reject/Remove) need
  `turbo_frame: "_top"` on the form — their redirect would otherwise render the
  trip page inside the modal.

  A body with almost nothing in it renders `shared/_sheet_add_chips`: one dashed
  `.chip-add` per missing fact, each just a `link_to` the item's **existing**
  edit form in the same `#modal` frame (no inline editing). The label list comes
  from `event_missing_facts` / `stay_missing_facts`, and the block is gated on
  `editable_by?`.

## Tabs are a URL parameter

The trip page's panels are chosen **server-side**, from `?tab=`:

- `TripPage#trip_tab_param` validates it against `trip_tabs_for(@vacation)` —
  the tabs that exist **in this trip's phase**, so `?tab=events` on a preplan
  trip falls back to `home` rather than shipping a page with no panel visible.
  `load_trip_page` sets `@active_tab`; `render_overlay` overrides it with the
  modal spec's `tab:` so a deep-linked sheet opens over its own tab.
- The view asks `trip_panel_hidden(name)` / `trip_tab_active_class(name)`
  (`VacationsHelper`), so the HTML ships with exactly one panel visible, the
  right nav row lit and the trip bar already hidden on Home. No flash, and it's
  assertable without a browser (`test/integration/trip_tab_landing_test.rb`).
- **Every redirect that lands on the trip page names its tab** —
  `vacation_path(v, tab: "events")` — because a fragment cannot survive a
  redirect (see Gotchas). Two deliberate exceptions:
  - **Phase transitions** (`start` / `finish` / `reopen` / `begin_planning`)
    land on Home, where the phase cards are.
  - **Membership writes use `redirect_back fallback_location:`**, because the
    roster is two surfaces at two widths — the `members` panel is `lg:hidden`
    and the desktop rail shows the same thing. **Never redirect to a tab that a
    breakpoint can hide**: the server can't see the viewport, and naming it
    lands desktop on a blank column. `members` is the only such panel today.
    `tabs_controller` also heals it client-side (`showRenderable`), which covers
    a bookmarked `?tab=members` opened on a wide screen.
- `tabs_controller` only handles switching after load and a `#name` deep link
  (which the server can't see). `select()` writes **both** `?tab=` and the
  fragment, so a Turbo refresh — which re-fetches the current URL — comes back to
  the same panel. A modified click (cmd/ctrl/shift/alt) is left to the browser:
  these controls are real `<a href="#home">` links.

- **A link that opens another panel is both things at once.**
  `VacationsHelper#trip_tab_link_to` writes the real `?tab=` href *and*
  `data-action="tabs#select"` + `data-tab-name`, so a copied URL, a middle click
  and a reader with no JS all work, while a plain click switches panel in place
  with no round trip. Home's cards are built from it. Note it deliberately does
  **not** set `data-tabs-target="tab"`: that target list is what gets
  `.tab-active` toggled onto it, which belongs to nav controls, not to cards.

`notifications/show` uses the same controller with no server-side half; it just
adopts whichever panel was rendered visible.

## Flash is a toast

Flash renders **once, globally**, in the layout as a fixed toast that slides in
and auto-dismisses (`layouts/_flash` + the `toast` controller). It is deliberately
outside the layout flow so it never shifts content.

Don't add `render "layouts/flash"` inside a page — you'll get two. Note that a
Turbo Stream response that only updates a frame won't show a flash at all, which
is why `respond_saved` morph-refreshes the page.

## Form fields

`FormsHelper` gives two helpers; use them instead of hand-rolling markup:

- `float_field(f, :name, "Label", :text_field, **opts)` — FormBuilder fields.
  Pass a block for custom inputs (selects, autocomplete).
- `float_box("Label", for_id: "code")` — inputs built with tag helpers.

## Stack floating chrome, don't offset it

Two controls floating over the same corner, each positioned with its own `bottom`,
will collide the moment either one grows. The Map tab's "Show what's in range"
chip was offset above the day scrubber; adding a row of preset buttons to the
scrubber pushed it up under the chip, and the number had to be retuned.

Put them in one flex column anchored to the corner instead (`.map-dock`), so the
layout has no magic number to get wrong. Where that container has to override the
children's own positioning, **win on specificity, not on source order**:
`.map-dock > *` and `.map-list` are both 0-1-0, so whichever comes later wins, and
a rule that depends on that is broken by any future reshuffle of the file —
silently. Over-qualify it (`.map-chrome .map-dock > .map-list`) and the position
in the file stops mattering.

A screenshot will not always catch this — it depends on the content. Assert it:

```ruby
assert_not overlapping?(".map-list-toggle", ".map-scrubber")
```

## `min-width: auto` is why a form scrolls sideways on a phone

A flex or grid item will **not shrink below its content's min-content width**,
because `min-width` defaults to `auto` for them. So any item with a large
intrinsic width forces its whole ancestor chain wider than the screen:

- a native **`<input type="date">` / `="time"`** — and Firefox with a *mobile* user
  agent renders these far wider than headless Chrome, which is why this reached a
  user before it reached the suite;
- a **`<select>`**, whose min-content is its longest option ("Transport");
- any fixed-width cell (`w-28`) that is not allowed to give.

The sideways scroll then appears *inside the form*, not on the page: a container
with `overflow-y: auto` computes its **x axis to `auto` as well**, so the sheet
body scrolls while `document.scrollWidth` looks perfectly fine. Probing the
document will tell you there is no problem.

**The fix is `min-width: 0` on every item in the chain** — `.float-field`,
`.float-input`, and each cell of a row. `test/system/form_widths_test.rb` guards
every form at 402 / 375 / 320 and *names the element to blame* when it fails.

To find one by hand, ask which elements pass the container's right edge (not
which are wider than the viewport), and report only the shallowest — a wide
parent explains its children:

```js
const body = document.querySelector(".form-sheet-body")
const edge = body.getBoundingClientRect().right
;[...body.querySelectorAll("*")].filter(el => el.getBoundingClientRect().right > edge + 1)
```

## `form_with`'s builder object can be `false`

`form_with(model:)` defaults to **`false`**, not `nil`. A scope-only form —

```erb
<%= form_with(url: some_path, scope: :travel_plan) do |f| %>
```

— hands you a builder whose `f.object` is literally `false`. So this does *not*
protect you:

```erb
<% pinned = f.object&.latitude.present? %>   # NoMethodError for false
```

Use `respond_to?` (or check the object explicitly) in any partial that may be
rendered by both a model-backed and a scope-only form:

```erb
<% record = f.object %>
<% pinned = record.respond_to?(:latitude) && record.latitude.present? %>
```

The symptom is `undefined method 'x' for false` from a partial that works fine
everywhere else — the giveaway is that the *one* form breaking it is the one
without a `model:`.

## You cannot make a translucent token opaque by mixing it

`--surface` in this app is **already translucent** — `rgba(255,255,255,0.72)` in
light, `0.62` in dark — because the whole surface language is frosted glass over a
page background. So this does nothing useful:

```css
/* 92% -> 98% moved the real alpha from 0.66 to 0.71. */
background-color: color-mix(in oklab, var(--surface) 98%, transparent);
```

Mixing toward `transparent` can only ever take alpha *down* from 0.72. If you need
an opaque control — the Map tab's floating chrome, for instance, which is
unreadable over map tiles otherwise — stack the surface over an opaque base
instead:

```css
background-color: var(--bg-base);
background-image: linear-gradient(var(--surface), var(--surface));
```

The symptom is a change that visibly does almost nothing when the numbers say it
should. Measure `getComputedStyle(el).backgroundColor`: an opaque colour computes
as `rgb(...)`, anything see-through as `rgba(...)`.

## Leaflet rewrites its own controls' innerHTML

The attribution control regenerates its contents on every `layeradd`. Anything
you append or prepend *inside* it survives until the first marker goes on, and
then silently disappears — the class you added stays, so it looks like a CSS
problem rather than a DOM one.

Put custom chrome **beside** the control, in the same corner container, and have
it toggle a class on the control instead. And call
`L.DomEvent.disableClickPropagation(el)` on it: Leaflet listens on the map
container, so a plain `stopPropagation` still lets the map's own click fire and
undo what the tap just did.

**Smooth pinch-to-zoom was attempted and reverted.** A trackpad pinch reaches the
browser as `wheel` events with `ctrlKey` set, and the Map tab already zooms on
those — but only in whole steps. Making it smooth needs `zoomSnap: 0`, an
accumulated target (`getZoom()` is stale mid-animation), and a per-frame apply;
all three were built and it still looked wrong, because the tiles blank while the
new level loads and nothing tried would keep the old ones on screen. Two things
to know before trying again: a stubbed tile URL loads instantly, so **the suite
cannot see the problem**, and an unthrottled implementation cost **277 tile
requests** for one gesture — which is billed.

**Leaflet styles the inside of its popups.** `.leaflet-popup-content p` gets
`margin: 1.3em 0`, and the wrapper and tail are painted white with `color: #333`
— so on a dark theme you get dark text on a dark card, a white spike pointing at
the pin, and 34px of air around any paragraph. All three have to be undone
explicitly; none of them come from the app's own CSS, which is why they read as
inexplicable spacing and contrast bugs. The popup is also a **surface**, so it
belongs in `sakura_night`'s on-surface selector list.

**A Leaflet popup cannot be raised above the map's floating chrome.** The popup
pane lives inside `.leaflet-map-pane`, which is `transform`ed and therefore its
own stacking context — no `z-index` escapes it. Move the *map* instead:
`autoPanPaddingTopLeft` / `autoPanPaddingBottomRight` on `bindPopup`, measured
from the chrome's real height rather than guessed (the day scrubber grows with
its month rail).

While debugging any of this, **scope your selectors to the map you mean**. The
trip page carries a second Leaflet map inside every located event's card, so
`document.querySelector(".leaflet-…")` finds the wrong one and the measurements
look inexplicable.

## An impossible min/max makes a date picker refuse everything

A native date input given `min` later than `max` does not error and does not look
broken. It silently rejects every value you try, which a user reports as *"it
says you can't choose that"* — with no clue where the constraint came from.

The event form built one by accident. It clamps the pickers to the chosen place's
range and *additionally* kept start and end ordered, by deriving the start's
`max` from the end's current value. Move a place from the 2nd to the 3rd and its
activities keep their old times, so the start got `min = the 3rd` (the new place
bound) and `max = the 2nd` (the stale end). Empty range — and the activity could
no longer be moved onto the place it belongs to, which was the one repair the
user was trying to make. Toggling "All day" or "No end" didn't help either,
because the ordering was applied from an end input that was no longer visible.

The activity form has since dropped the switches (a time is what makes an event
timed, so nothing can contradict anything), and only `start_on` is clamped now —
but the rules the episode produced still hold wherever two sources set a bound:

- **A convenience constraint may never contradict an authoritative one.** The
  bounds come from the place or the trip; start/end ordering sits on top. A value
  that is itself outside the bounds is stale and is ignored as a constraint
  (`within()`).
- **The ordering is asymmetric.** The end follows the start even while hidden —
  so the floor is already right when the reader switches the end on — but the
  start is only constrained by an end that is *in play*. Making both directions
  conditional breaks `date_range_bounds_test`, which is there for exactly that.
- **`refresh()` must recompute the bounds**, because the switches change which
  end input is in play.

Generally: whenever `min`/`max` come from more than one source, assert
`min <= max` in a test, on the real element. The picker will not tell you.

### Order a same-day pair with `setCustomValidity`, not `min`

`min` on a **date** input is what keeps a From/To pair ordered
(`date_range_controller`). On a **time** input it can't do the same job: the two
times only need ordering when both ends fall on the same day, so the constraint
comes and goes as the dates change, and a stale `min` left on the field is the
empty-range trap above in miniature.

The place form instead recomputes `endTime.setCustomValidity(...)` on every
change. Native constraint validation then blocks the submit with the app's own
sentence, no round trip and nothing left on the element to go stale. Assert it
the way the browser sees it:

```ruby
page.evaluate_script("document.querySelector(\"input[name='event[end_time]']\").validationMessage")
```

The server keeps its own validation regardless — the form is the courtesy, not
the rule.

## A sticky heading that reads as a floating box

Two things make one look like a card someone dropped on the list rather than a
label the list scrolls under — both visible in the emoji picker's group headings
before they were fixed:

1. **A gap above it**, where rows sail past the heading in full view. Two things
   cause it, and both have to go: a `padding-top` on the scrollport (give it none
   and let the heading carry that space as its own padding), and the engines'
   disagreement about whether a sticky item's scrollport is the scroller's
   padding box or its content box. Don't pick a side — **overshoot the pin**:

   ```css
   top: -0.5rem;              /* sticks half a rem above the edge */
   padding-top: 1.05rem;      /* paid back, so the text lands where it did */
   ```

   The solid band then reaches the top edge whichever answer the browser gives.
   Verify it by asking the document, not by looking:
   `document.elementFromPoint(x, gridRect.top + 1)` must be the heading.

   Neither of those shows up while the page is *moving*, though. Firefox scrolls
   on the compositor (APZ), and a sticky element that isn't on its own layer is
   repositioned a frame late — it slides off the top edge during a flick and
   snaps back when the scroll settles. Every measurement you can take is clean,
   because they all run at rest. Two fixes together: `will-change: transform` on
   the sticky element so the compositor can move it in step, and a fade that
   belongs to the **non-scrolling** header above it (`.emoji-panel-head::after`,
   hanging into the top of the scroller) — that one cannot lag, because it never
   moves. The second also gives search results, which have no headings at all,
   the same soft top edge.

   If a user reports this, the question that separates it from a layout bug is
   *"is it still there once the scrolling stops?"* — nothing you can measure
   locally will tell you.
2. **A hard bottom edge**, which slices whatever passes under it. Fade it instead:
   solid for most of its height, transparent at the foot, with the fade living in
   the heading's own `padding-bottom` so at rest it covers nothing.

The heading must also be **opaque**, and exactly the colour of what it sits on —
see the translucent-token gotcha above. `.emoji-panel` paints `--surface` over
`--bg-base` for that reason alone, and the heading repeats the same two layers as
gradients so the seam cannot show:

```css
background-image:
  linear-gradient(to bottom, var(--surface) 62%, transparent 100%),
  linear-gradient(to bottom, var(--bg-base) 62%, transparent 100%);
```

Bleed it the full width too (negative side margins matching the scrollport's
padding); an inset background is the third thing that reads as a box.

## A Float cannot hold end-of-day

`Time#end_of_day` is `23:59:59.999999999`. Converting it with
`(time.to_f * 1000)` **rounds up to the next whole second** — a double has nowhere
near the precision to hold nine decimal places at epoch magnitude — so the value
lands on **midnight the following day**.

The Map tab filters by overlap against epoch milliseconds, and this made every
span leak a day forward: a place ending on Aug 4 still appeared in a filter for
Aug 5. `.floor` does not save you, because the rounding happens in `to_f`, before
you ever see it. Use integer arithmetic:

```ruby
def map_millis(time)
  time.to_i * 1000 + (time.usec / 1000)   # to_i truncates, usec is exact
end
```

The symptom is subtle — everything looks *nearly* right, and only a boundary case
disagrees. If a date filter is off by exactly one day at the edges, suspect this
before you suspect the filter. `test/helpers/maps_helper_test.rb` pins it.

**The general rule:** send the browser epoch integers the server computed, and let
it do arithmetic on them. Never parse or build dates client-side — that is also
what put the chat day dividers a day out (see below).

## Absent is not an answer

A blank field can mean two different things — "hasn't replied" and "replied, and
the answer is nothing" — and a schema that stores only the value can't tell them
apart. Travel plans hit this: an empty `arrival_on` meant both "hasn't told us"
and "lives here, isn't travelling", so someone who *had* answered was nagged
forever by the guidance list, read as *"No arrival shared"* in the members rail,
and had no day count on Home.

The fix is a **state alongside the value** (`unset` / `not_travelling` /
`scheduled` on `TravelPlan`), and it only works if **every** surface is moved
over — the model predicate is the cheap half. Grep for the readers before
declaring it done; there were four here, and three of them phrased the question
as `if plan.arrival_on`.

Two rules that keep it from rotting:

- **Predicates read the value, not the state**, where the invariant makes them
  equivalent (`arrival? = arrival_on.present?`). A `before_validation` normalizer
  keeps the two in step, so a predicate keyed on the state would give a stale
  answer for an attribute assigned a moment ago and not yet validated.
- **A state with no value clears the value.** Otherwise a date left behind by
  someone switching to "already there" resurfaces the day they switch back.
- **Decide which one wins when both are present**, and key it on what the user
  just touched (`will_save_change_to_arrival_on?`). A row can arrive carrying both
  a date and "not travelling"; if the date always wins, flipping the switch on a
  leg that already had one appears to do nothing at all.

## Chat

Messages render as bubbles. A message is rendered **once and broadcast to every
participant**, so per-reader styling can't happen server-side (see Gotchas) — the
`own-message` controller adds `.is-own` client-side by comparing a
`current-user-id` meta tag.

**Grouping is client-side too**, and for a second reason: the server doesn't know
what the reader already has above a new row, and rows arrive one at a time.
`message_group_controller`, mounted on `#messages`, walks the list on connect and
on every `childList` mutation and stamps `.is-first` / `.is-last` on each `.msg`.
Everything it needs is stamped on the row by `MessagesHelper#message_row_data`:
`data-msg-sender`, `data-msg-day`, and `data-msg-day-label`. Consequences worth
keeping:

- **Appending a message only changes classes on the row above it.** Nothing is
  re-rendered, so a broadcast, a prepended "load earlier" page and a Turbo
  restore all run the same pass.
- **Day dividers are rebuilt from scratch** on every pass (removed, then
  re-inserted), so repeated recomputes can't stack duplicates. There is always
  one above the **first** row, not only at changes — otherwise the oldest visible
  message has no date until "load earlier" reveals an older day, and a divider
  then appears retroactively above a row that was already on screen.
- **Grouping never asks which side a row is on.** `.is-own` is applied by a
  different controller; depending on it would be an ordering race. The side
  classes only *mirror* the corner rules.
- **The day key is absolute and server-side; only the wording is client-side.**
  `data-msg-day` is resolved in the app's zone — the browser must never derive a
  message's day from its own clock — and `data-msg-day-label` is an absolute
  label ("Monday, Aug 17"). The controller upgrades that to "Today" / "Yesterday"
  when the key matches the reader's date. Baking "Today" server-side is a lie the
  moment the page outlives the day: at 00:01 every row still says it, and "load
  earlier" stamps it above what is now yesterday.
- **Spacing carries the structure** — `#messages` has no `space-y-*`; each row's
  `padding-top` comes from its grouping class.
- **`chat-scroll` re-pins on a settled frame**, so the two controllers on
  `#messages` don't have to be ordered (see Gotchas).

## Locations

Any location with coordinates is a button opening `maps/_directions_modal`
(Leaflet map + "Open in Google/Apple/Waze"). Options: `align: "end"` for
right-aligned columns, `icon: false` where the layout already shows a pin.
Marker popups keep the inline `maps/_directions` chips; the detail sheet folds
the map and `maps/_directions_buttons` behind its location line
(`maps/_location_disclosure`) instead of behind a dialog.

---

# Gotchas

### Turbo

- **A controller that owns DOM state must re-assert it after a morph.** A trip
  page re-renders whenever anyone changes anything, from a server that knows
  nothing about what *this* reader has collapsed, filtered or opened. Everything
  a Stimulus controller wrote into the DOM — `hidden`, `aria-pressed`, a count,
  a label — is rewritten back to the server's version. The controller *instance*
  survives (same element, so no `connect()`), and so does its own state, so the
  fix is to listen for `turbo:morph` on `document` and put the DOM back:
  `disclosure_controller` re-applies its collapsed state, `map_filter_controller`
  re-applies the day range. Both were real bugs: a friend adding an activity
  re-opened every section you had closed and reset the map to the whole trip.
- **A frame whose content came from its own navigation must be skipped, not
  morphed.** The trip page renders `turbo-frame#chat` *empty* — the conversation
  in it was loaded by clicking a link — so morphing the page closed the chat
  someone was reading. `live_refresh.js` cancels `turbo:before-morph-element` for
  that frame. `data-turbo-permanent` is the wrong tool here: permanent elements
  are matched by id across pages, so trip A's open conversation would follow you
  into trip B.
- **A `<dialog>`'s `close` event never reaches `document` if the dialog is
  removed in the same tick.** The spec fires `close` as a *queued task*, and
  `modal_controller` closes and then detaches the element — by the time the event
  runs, its propagation path is a detached node, so even a **capture** listener on
  `document` never sees it. `live_refresh.js` polls for `dialog[open]` instead.
  Two hours went into "why doesn't my listener fire".
- **A live map must be two elements.** Morph would rip Leaflet's DOM out of a
  single container, and re-creating a map re-fetches its tiles, which are billed.
  `maps/_map` renders a data-carrying outer div (its `markers` value is morphed
  freely, and `map_controller#markersValueChanged` redraws the pins) around a
  `data-turbo-permanent` inner canvas Leaflet owns. Permanence needs a **stable
  id**, which is why every caller passes one.
- **`turbo_stream.refresh` is silently skipped** unless you pass
  `request_id: nil`. Turbo tags the refresh with the submitting request's id and
  ignores its own — the modal closes but the page never updates.
- **`button_to` renders its own `<form>`**, so it can't sit inside `form_with`.
  Put the action row outside the form and point the submit button back with
  `form="the-form-id"`.
- **Every link inside a frame needs an explicit target.** A link with no
  `data-turbo-frame` navigates *within its frame*, so the destination must answer
  with a matching frame or Turbo renders "Content missing". This bit the chat
  mentions: they worked as plain links until the conversation moved inside the
  trip page's `#chat` frame, and then silently broke. When you put an existing
  view inside a frame, audit every link it contains.
- **Frame-scoped redirects**: a destroy that redirects elsewhere (e.g. deleting a
  trip → the vacations list) needs `data-turbo-frame="_top"`, or the response is
  rendered *inside* the modal frame.
- **A Stimulus action can only bind to the controller's own subtree.**
  `shared/_modal`'s header is a *sibling* of the body a sheet's controller is
  mounted in, so `data-action="sheet-gallery#…"` there silently does nothing.
  Reach such a node in `connect()`
  (`this.element.closest("dialog").querySelector(…)`) and add/remove the listener
  yourself — or, better, keep the control inside the controller's own element.
  Putting the controller on the dialog instead would apply it to every modal.
- **A fragment can never survive a redirect, so don't make one carry state.**
  Turbo submits with `fetch` and then visits `response.url`; a fetch response URL
  never carries a fragment, and the server never sees one in the first place. So
  `redirect_to vacation_path(v, anchor: "dates")` arrives as a bare
  `/vacations/5` and anything reading `location.hash` falls back to its default.
  Compensating client-side is a trap: it only works while Turbo's current
  location *has* no fragment (then the redirect looks like a same-URL refresh and
  morphs, so the controller instance survives). After a deep link — or after a
  `turbo_stream.refresh` adopted a hashed URL — the same redirect is a *different*
  URL, full-renders, and `connect()` sees an empty hash. The fix is a **query
  param**: the trip page takes `?tab=events`, picks the open panel server-side
  (`TripPage#trip_tab_param`, rendering every other panel `hidden`), and every
  trip-scoped redirect names the tab that owns its action. See *Tabs are a URL
  parameter* above.

- **A Turbo Stream aimed at a missing id is a silent no-op**, which makes it a
  cheap way to update an optional second surface: `reactions/toggle` replaces the
  card *and* the sheet's reaction block, and the sheet one just doesn't fire when
  the sheet isn't open. It also means a typo'd id fails silently — assert the
  update in a system test.
- **Broadcasts render outside a request** — no Warden, so **`current_user` raises**
  in any partial reachable from a `broadcast_*` callback. And the same HTML goes
  to everyone, so per-viewer differences must be client-side.

### CSS

- **Tailwind utilities outrank component-layer classes.** A `lg:grid-cols-[…]`
  utility silently beat the `.trip-grid` rule that collapses the members rail.
  If a component class must win, don't also set that property with a utility.
- **Declare `display` outside media queries.** Rules for a desktop-only element
  defined *only* inside `@media (min-width: 1024px)` leave it visible on mobile
  (the members reopen handle shipped broken this way).
- **Dialogs animate via `@starting-style` + `transition-behavior: allow-discrete`**
  (see `.app-modal`) — pure CSS, so it works no matter which controller opens the
  dialog, and it animates *closing* too, which a JS class-toggle misses.
- **`.form-modal` must be a flex column** with a `min-height: 0` scroll body, or
  long forms overflow and the submit button is clipped out of reach. A pinned
  footer (`.form-sheet-foot`) is safe *because* of that: it is a third flex child
  with `flex: 0 0 auto`, and the body keeps `flex: 1` + `min-height: 0`. Don't
  reach for `position: sticky` inside the body instead — that reintroduces the
  clipping this layout exists to prevent.
- **`button_to`'s `<form>` is the flex child, not the button.** Giving the button
  `flex: 1` inside a flex row (the sheet footer's `.btn-sheet`) does nothing —
  the wrapper form is what the row lays out, and it shrink-wraps. Pass
  `form_class: "button_to btn-sheet-form"` so the form stretches and the button
  fills it. Symptom: a `link_to` and a `button_to` styled identically come out
  different widths.
- **Writing `backdrop-filter` before its `-webkit-` alias kills the blur.**
  Write the pair in the usual order

  ```css
  backdrop-filter: blur(14px);
  -webkit-backdrop-filter: blur(14px);   /* ← unprefixed first: the pair collapses */
  ```

  and Lightning CSS collapses the two into **only** the prefixed alias, which
  Chrome no longer accepts (measured, HeadlessChrome 151:
  `CSS.supports("backdrop-filter: blur(1px)")` → `true`,
  `CSS.supports("-webkit-backdrop-filter: blur(1px)")` → `false`). Declare the
  **unprefixed property alone** and the build emits both, correctly — that is
  why `.form-sheet-head` / `-foot` are the only surfaces in the app that
  actually blur (`getComputedStyle(…).backdropFilter` → `blur(8px)`, against
  `none` for `.app-card`, `.app-topbar` and everything else that writes the
  pair). Order is what decides it, not the alias itself — writing `-webkit-`
  *first* also survives — but every pair in this codebase is unprefixed-first,
  so here the fix really is one deleted line per rule.

  Count it in the **build**, not the source — and note a plain
  `grep -o "backdrop-filter:…"` is useless, since `-webkit-backdrop-filter:`
  contains that string and every hit looks unprefixed. Keep the prefix in the
  match:

  ```bash
  perl -ne 'while(/(-webkit-)?backdrop-filter:[^;}]*/g){print "$&\n"}' \
    app/assets/builds/tailwind.css | sort | uniq -c
  # 13 -webkit-backdrop-filter:…   ← dead
  #  2 backdrop-filter:blur(8px)   ← the two that work
  ```

  The fix is one deleted line per rule, but restoring blur on the top bar, the
  bottom bar and every card is a **visual change nobody has asked for** — leave
  it to the maintainer. `.trip-bar` sidesteps it with an opaque background,
  because it is the one surface whose legibility depended on the blur.

- **A `flex: 1` chain only caps a child if some ancestor has a *definite*
  height.** The chat panel fills the trip page's main column by stretching:
  `.trip-main` → `.trip-panels` → `.chat-panel` → the `#chat` frame → the card,
  each `flex: 1; min-height: 0`. Written with `min-height: calc(100dvh - …)` on
  `.trip-main` it looked right on an empty channel and broke on a full one —
  min-height is not a definite height, so `flex-basis: 0` resolved against
  *content*, the column grew, and the page scrolled. Measured at 390×850 with a
  40-message backlog: a 1753px document, composer 886px below the fold. Use
  `height`, and let `overflow` inside do the work.
- **`space-y-*` on a stack where only one child is visible leaves a dead margin
  under it.** The utility keys off *source order*
  (`:not(:last-child) { margin-bottom }`), not visibility, so the trip page's
  one visible panel kept a 2rem bottom margin for the hidden panels below it —
  invisible until something had to fill the column exactly, then 32px short.
  The wrapper carries no `space-y-*` now; don't add one back.
- **You don't need to guard a component-layer `display` against `[hidden]`.**
  Preflight's rule is `[hidden]:where(:not([hidden=until-found])) { display:
  none !important }` — measured in the build, and measured in the browser by
  injecting `@layer components { … { display: flex } }` onto a hidden element:
  it stayed `none`. `:not([hidden])` in the chat rules is there to express
  *"this panel is the open one"* for the `:has()` guards, not to keep closed
  panels closed.
- **A `:has()` rule keyed on frame content must also check the frame is on
  screen.** `.trip-grid:has(#chat #messages) .bottom-bar { display: none }` is
  the mechanism that gives an open channel the whole phone screen — but the
  `#chat` frame keeps its conversation after the reader leaves the Chat tab, so
  without `.chat-panel:not([hidden])` in the selector the tab bar also vanishes
  on Home. Reachable in one tap: the trip bar's Home pill.

- **Masks beat coloured SVGs** for anything tinted by a token: `.app-check`'s tick
  is a mask filled with `--on-accent`, because some themes (sunset) need a *dark*
  tick on a light accent.

- **`fields_for` appends its hidden `id` AFTER the block**, so if a nested-fields
  partial's root element *is* the row, the id lands **outside** it. Anything that
  inspects the row (a remove button deciding saved-vs-new) then can't see it, and
  the orphaned id submits alone — with no other attributes, `reject_if` silently
  discards the change and the record survives. Pass `include_id: false` and render
  `f.hidden_field :id` inside the row yourself. Cost lines shipped broken this way.

- **A MutationObserver that edits its own subtree re-enters itself.**
  `message_group` inserts and removes day dividers inside the very element it
  observes for `childList`. Disconnect the observer for the duration of the pass
  and re-observe in a `finally`, or the first divider insert loops forever.
- **Don't order two MutationObservers on one element — make the second one
  idempotent.** `#messages` carries both `message-group` and `chat-scroll`, and a
  message that opens a new calendar day grows the list *twice* in one tick: the
  row, then the divider `message-group` inserts above it. Measured, `chat-scroll`
  ran first, pinned to `scrollHeight` 997, and the divider then made it 1062 — the
  arriving message sat 65px below the fold. Listing the controllers in the other
  order is not a fix you can rely on. `chat-scroll#pinToBottom` instead pins
  immediately *and* again in a `requestAnimationFrame`, which is after every
  observer callback for that tick and after layout.
- **A scroll event measures the DOM as it is when it's *delivered*, not when you
  scrolled.** The re-pin above only runs `if (this.pinned)`, so scrolling away is
  never overridden — and that is exactly what makes the `pinning` flag
  load-bearing rather than decoration. The scroll event from the *immediate* pin
  is dispatched in the next rendering step, by which time the divider has landed,
  so `chat-scroll`'s "am I near the bottom?" handler sees a 65px gap, concludes
  the reader scrolled away, clears `pinned`, and cancels the very re-pin meant to
  close that gap. `pinning` makes the handler ignore the controller's own
  scrolling for that frame, so `pinned` keeps meaning "the reader is following
  along" rather than "our own scroll landed short". Verified both ways: delete
  the guard and `chat_test`'s day-crossing case fails at *"was 65px short"*.
  The pairing is the point: an *unconditional* re-pin passes the same test, but
  then the flag guards nothing — so don't "simplify" one without the other. The
  reader-scrolled-away case is held by `onMutations`, which never calls
  `pinToBottom` unless `pinned`; the `if (this.pinned)` inside the frame only
  covers a scroll that lands mid-pin.

### Third-party

- **Cropper.js measures its container the instant the dialog opens** — that
  dialog must not have a transform (hence `.app-modal-plain`), or the crop box is
  scaled wrong.
- **Leaflet can't size a hidden container.** The map controller re-fits via a
  `ResizeObserver`; if you reveal a map, you don't need to do anything, but don't
  assume dimensions at connect time. Verified for the detail sheet's collapsed
  map: it fills its box and loads tiles on first expand, at 1250px and 390px.

### Testing

- **Capybara matches the *rendered* text, not the source.** `text-transform:
  uppercase` (`.sheet-kind`) makes `assert_text "Stay ·"` fail — while unhelpfully
  reporting it *was* found case-insensitively. Assert the uppercase form, or use
  a regex.
- **`make_visible` doesn't wait for a dialog to open.** `attach_file …,
  make_visible: true` searches with `visible: :all`, so it finds the input while
  the overlay is still a closed `<dialog>` (`display: none`); it then styles the
  input, whose *ancestor* is what's hidden, and fails with "the style changes in
  :make_visible did not make the file input visible". Assert `dialog[open]` first.
- **A form that saves inside an overlay ends with a Turbo page refresh, not a
  navigation**, so Capybara has nothing to wait for. Sync on the flash
  (`assert_text "Event added"`) before asserting on the refreshed page.
- **Headless Chrome reports `hover: hover` even under a mobile device override.**
  `Emulation.setDeviceMetricsOverride(mobile: true)` does *not* flip the `hover` /
  `pointer` media features, and `Emulation.setEmulatedMedia`'s `features` list
  doesn't accept them either — so a `@media (hover: none)` branch silently never
  renders and "I checked mobile" is false for it. What does work is
  `execute_cdp("Emulation.setTouchEmulationEnabled", enabled: true, maxTouchPoints: 5)`
  — re-measured, that *does* make `matchMedia('(hover: none)').matches` true.
  Assert that before trusting a screenshot of a touch-only branch. Better still,
  don't have one: a `@media (hover: none)` block is a whole second layout that
  every phone user gets and almost nothing exercises. The chat's tap-to-reveal
  timestamps ship as *one* layout that hover merely adds a trigger to.
- **A broadcast sent right after you open a channel can beat the cable
  subscription.** In a system test, creating a message from the test process the
  instant the chat frame renders means the row never arrives — Capybara waits for
  markup that was appended to a stream nobody was listening to yet, and the
  failure looks like "broadcasting is broken". Waiting for the *markup* isn't
  enough; wait for the subscription: Turbo stamps `connected` on the element, so
  `assert_selector "turbo-frame#chat turbo-cable-stream-source[connected]",
  visible: :all` is the deterministic sync point (a `sleep` also "fixes" it,
  which is how this hides as flake).

- **A Capybara `visit` that only changes the URL fragment doesn't reload the
  page.** The trip page's `tabs` controller now also listens for `hashchange`, so
  a second `visit vacation_path(v, anchor: "stays")` does switch panel — but any
  *other* controller reading `location.hash` in `connect()` still won't re-run.
  Symptom: "Unable to find visible css …" for markup you can see in the source.
  Click the tab instead — and click it *after* the save has settled, because the Turbo
  refresh that follows a save re-renders every panel with its server-side
  `hidden` and morphing doesn't re-run `connect()`.
- **A flash toast is invisible for its first frame and gone after 4.5s.** It
  animates from `opacity: 0` (which Selenium reports as not displayed) and
  auto-dismisses, so `assert_text "Saved"` can fail *both* too early and too
  late, unhelpfully reporting "found 1 time including non-visible text". To sync
  on a save landing rather than to assert the wording, use
  `assert_selector ".toast", text: "…", visible: :all`.
- **Don't filter `payload[:cached]` out of a query-count test.** It looks
  obviously right and it silently throws most of the work away, because Rails'
  query cache survives across requests *within one test* — so on the second and
  later renders nearly every statement arrives flagged `cached: true` and your
  counter reports a handful. (Measured here: a **first** render is 65 queries
  with 23 cached; the same render repeated reports 3 once `cached` is filtered.)
  Count everything except `payload[:name] in %w[SCHEMA TRANSACTION]`, and be
  aware which render you are measuring.
- **A cloned popover is a second *visible* copy of everything inside it.** The
  coverage strip's hover pop is a `cloneNode` of the day's row, so while it is up
  the page can hold two visible links reading "Harbour walk", pointing at markup
  you never wrote twice. `inert` + `aria-hidden` on the pop fix that for
  assistive tech but not for Capybara, whose visibility check is CSS-only. Two
  distinct traps, both measured:
  - **Ambiguity.** Selecting a day dismisses the pop, so clicking a column is
    *not* enough to produce it. What is: the panel open on one day while you
    hover another that shares a multi-day item — then that item's link really is
    on screen twice. Scope the click (`within(".cov-panel") { … }`).
  - **The clone isn't clickable.** `.cov-pop` is `pointer-events: none`, so
    hovering and then clicking the link you can see raises
    `ElementClickInterceptedError`. The visible copy is the decoration; the real
    control is in the panel below.
- **A legend that reuses the real component classes counts itself.** The
  strip's key is deliberately built from `.cov-night.is-covered` and friends, so
  it can never drift from what the strip draws — which means
  `assert_select ".cov-night.is-covered", 2` finds three. Scope state
  assertions to `.cov-strip`.
- **Un-hiding and animating in the same tick means no animation.** A collapsed
  panel is `display: none`, so it has no height to grow *from*: set `hidden =
  false` and change the animated property together and the browser computes one
  style, sees no starting value, and the panel simply appears — while collapsing,
  which has a real starting value, animates fine. Symptom: "it animates closed
  but not open." `requestAnimationFrame` is **not** a reliable fix, because the
  un-hide and the change can still land in the same recalculation; read a layout
  property (`void el.offsetHeight`) between them instead. See
  `disclosure_controller`.
- **Animating a bulk action is how you make a suite flaky.** One day sliding open
  is feedback for the tap that caused it; "Expand all" animating eight at once is
  noise — and it put `event_places_test` into order-dependent flake, because
  Capybara checks visibility while the rows are still mid-transition. Bulk
  callers pass `{ animate: false }` (see `disclosure-group` → `disclosure`), which
  sets the state in one tick and stamps `data-instant` so the CSS can't transition
  it either. The same reasoning applies to anything that changes many elements at
  once.
- **A test that seeds `1.hour.ago` is a test that fails after midnight.** The app
  runs in UTC, so for the couple of hours either side of UTC midnight a relative
  seed lands on *yesterday* — and rules that treat yesterday differently (Today's
  list drops a carried-over item once it has ended) start firing correctly on
  data the test didn't mean. Anchor time-sensitive seeds with
  `travel_to Time.zone.now.midday`. The same clock caught a real bug in the chat
  day dividers: the wording was derived from the *browser's* date while the key
  came from the server's, so a message posted today read "Yesterday" for any
  reader whose zone was ahead of UTC. The server now hands the client its own
  today (`data-message-group-today-value`).
- **A viewport a test changes is shared with every test after it.** The browser
  survives the whole serial run, so a `resize_to` or an
  `Emulation.setDeviceMetricsOverride` left in place leaks — and the failure
  lands somewhere else entirely (a sidebar row scrolled off a 278px viewport; a
  desktop-only element "missing" under a phone override). It reads as flake and
  it isn't. `ApplicationSystemTestCase`'s teardown now clears the device
  override for every test, so a phone helper needs no `ensure`; a `resize_to`
  still has to put the size back itself.
- **`evaluate_script` doesn't wait; Capybara's matchers do.** Sampling
  `innerText` right after an action that re-renders a panel can land in the frame
  after the element is un-hidden but before it has laid out, and read `""` — an
  intermittent failure that passes eight runs out of ten and tells you nothing
  when it doesn't. To assert "this region isn't blank", use the waiting matcher:
  `assert_selector ".region", text: /\S/`. Reach for `evaluate_script` when you
  need a *number* (a rect, a computed style), and only after a matcher has
  already synced you to the state you're measuring.
- **A query-count assertion wants two large samples, not one small and one
  large.** Some call sites re-ask for the same rows a constant number of extra
  times, so going from 2 events to 14 moves the count by a couple even with no
  N+1 at all. Compare *n* against *2n* and assert equality: a per-row query
  still shows up, a constant doesn't. See `trip_home_queries_test`.
- **A page-level query-count test scales with the roster, not just the
  itinerary.** Measured on the trip page: three extra accepted members cost 8
  more queries in *every* phase — the members rail, the invite dialog and the
  preplan turnout tallies each ask per person, all of it pre-existing. So a
  "twice the people, same count" assertion fails on somebody else's N+1 and
  tells you nothing about the thing you just wrote. Double the **itinerary**
  (which is clean) at page level, and pin per-person derivation where it lives —
  `TripHome`'s zero-query test.
- **`window.resize_to` can't go narrower than ~500px** in headless Chrome. Asking
  for 390 silently gives you 500, so "I checked mobile" can be false. That's still
  under `sm` (640), so breakpoint logic is genuinely exercised — but crowding at a
  real phone width is not. Use
  `execute_cdp("Emulation.setDeviceMetricsOverride", width: 390, …)` when width
  actually matters.

### Rails

- **`content_for` is dead across `render template:`.** When controller A answers
  with another controller's template (`render template: "vacations/show"`), a
  `content_for :modal` set inside that template never reaches the layout — no
  dialog, no error. Drive the layout slot from an ivar instead (`@modal`, see
  CODE_MAP).
- **`time_field` / `datetime_field` emit seconds** (`09:30:00.000`), which makes
  browsers show a seconds spinner. Pass `include_seconds: false, step: 60`.
- **Preloading for rosters**: `Vacation#participants` queries per call. Use
  `#participant_list` (built from loaded associations) in lists, and preload
  `:author, { memberships: :user }`.
- **Never split a formatted money string on its punctuation.** `money_figure`
  once peeled the cents off with `/(?=[.,]\d+\z)/`; in JPY (precision 0) that
  matched the *thousands* separator, so ¥154,300 rendered as a display-size
  "¥154" with a muted ",300" — wrong by 1000×, and invisible to a suite whose
  fixtures are all EUR. Decide from `Currency.spec(code)[:precision]`; zero
  precision means one span. Anything reading a number back out of rendered text
  has the same hazard.
- **`f.check_box` can't state a negative preference positively.** A checkbox
  labelled "Show tips" storing `hide_trip_tips` looks like
  `f.check_box :hide_trip_tips, {}, "0", "1"` — and it renders **unchecked for
  everyone**. Rails decides "checked" for a boolean attribute by comparing it to
  `!!checked_value`, and `!!"0"` is `true`, so the false (= showing) case reads
  as unchecked and the true case as checked: exactly backwards, with no error.
  Emit the pair by hand instead — `hidden_field_tag "user[hide_trip_tips]", "1"`
  before a `check_box_tag "user[hide_trip_tips]", "0", !user.hide_trip_tips?` —
  or label the control after the column and accept the negative wording.
  (Settings › Appearance's "Show tips on my trips" is the one in the app.)
- **A clamped percentage is a bar width, not a sentence.** `finance_meter_pct`
  caps at 100 so a `.meter-fill` can't overflow its track; reusing it in prose
  made an over-pledge read "100% of the target". `finance_pct` is the uncapped
  twin — use it wherever the number is words rather than pixels.
- **Every system test errors in teardown with "`*` is not a valid URL".**
  Capybara 3.40's `reset!` clears browser storage with
  `Storage.clearDataForOrigin(origin: "*")`, which Chrome 158 rejects — the test
  body passes, then `after_teardown` fails. `ChromeOriginResetFix` in
  `test/application_system_test_case.rb` rewrites that call to clear cookies plus
  the app server's own origin. Drop it once Capybara ships a fix.
