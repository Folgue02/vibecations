# Map tab — phased plan

> **History.** All three phases shipped. What the Map tab *does* now lives in
> [`../DOMAIN.md`](../DOMAIN.md); how it is built lives in
> [`../DESIGN_SYSTEM.md`](../DESIGN_SYSTEM.md) (the `.map-*` and day-strip
> sections) and [`../CODE_MAP.md`](../CODE_MAP.md). This is the roadmap that got
> us there, kept for the reasoning behind the decisions — **not** current truth.

Imported from the `Trip Map.dc.html` design pass. The map stops being a List/Map
toggle inside Events (a decision recorded in
[RESTYLE_PLAN.md](RESTYLE_PLAN.md), now reversed) and becomes its
own tab: the map *is* the page, with floating chrome.

## Decisions already made

- **The map is the page.** No heading, no blurb, no card. It fills the content
  column and the chrome floats in the corners a map can spare: types top-left,
  days along the bottom, zoom on the right edge. The centre, where the pins are,
  is never covered.
- **Overlap, not start.** A range of Aug 2–4 keeps a stay that began on the 1st
  and an activity still running from the night before. Filtering by start date
  would empty a map that is mostly spans.
- **The legend *is* the filter.** A separate legend and type filter are the same
  four rows of information twice. One control: the dot explains the colour, the
  label names the type, the count says how many overlap the current range, and
  tapping turns it off. Off is a **hollow ring in the same hue** — greying it out
  would destroy the colour key exactly when the pins are hidden.
- **Four types, and travel is new to this map.** Places, activities and stays are
  plotted today; travel legs have coordinates but have only ever appeared in their
  own per-leg directions modal. They join here, needing a fifth kind colour.
- **Mobile placement: Map lives in the More sheet; Travel keeps its bottom-bar
  slot.** The designer argued for the reverse (Travel is write-once, a map is
  re-read) and warned that a tab in *More* is "the worst of both". The maintainer
  chose otherwise, deliberately. The mitigation is the next point.
- **Events loses its map, and gains a door.** The List/Map toggle and the
  in-Events map view are deleted — two maps is worse than one badly-placed one.
  In their place, a single **"View on map"** link that switches to the Map tab.
  People ask "where is this?" while reading the itinerary, so that is the doorway.
- **Preplan is unaffected.** `PREPLAN_TABS` has no events or stays, so there is
  nothing to plot. Map is a `PLANNED_TABS` entry only.

## Interaction rules settled here (not in the design)

- **Scrubber taps.** One rule, no modes: a tap **outside** the current range moves
  the **nearer end** to that day; a tap **inside** collapses the range to that
  single day. This extends in both directions, shrinks, and resets. (The design's
  own logic only extended forward from a single-day selection — once you had a
  two-day range, every tap reset it.)
- **Type chips below `sm`.** Labels drop; the dot and the count stay. The colour
  key and the density readout are the parts that carry meaning when there are only
  four types, and four labelled chips do not fit 390px inside the pill.
- **Time is disclosed, not displayed.** The scrubber shows "Any time" and hides a
  from/to pair behind it, defaulting to **00:00 / 23:59** — matching the rule that
  a missing time means midnight.

## The hard part: one honest interval per marker

Every type expresses its span differently, and the filter is only as good as this
mapping. Derive it **once**, server-side, into the marker payload:

| Type | Interval |
|---|---|
| Place | `start_on` 00:00 → `end_on` 23:59 |
| Stay | `start_date` 00:00 → `end_date` 23:59 |
| Activity | `starts_at` → the **existing** `TripHome#event_end` rule |
| Travel leg | the moment: `*_on` + `*_time`, or 00:00 when no time was given |

**Reuse `TripHome#event_end`, don't invent a second rule.** Note it is contextual —
an open-ended activity's assumed end depends on what else is scheduled
(`next_start_after`), so the same activity can end at different times as the
itinerary fills. That is already true on Home; the map must agree with it rather
than quietly disagree.

## Phases

Each phase is shippable on its own.

### Phase 1 — the tab ✅ shipped
- `map` added to `PLANNED_TABS`; desktop sidebar entry; **More sheet** entry.
- Marker payload gains `kind`, the interval above, a sub-label, and keeps the
  existing url/emoji/colour/directions.
- `--kind-travel` token (a fifth colour, far enough from indigo to survive a dark
  theme) + travel legs plotted for the first time. Must match the Leaflet pins —
  see the `--kind-*` note in DESIGN_SYSTEM.
- Merged legend/filter with live counts; the day scrubber with the tap rule above,
  presets ("Whole trip" is the reset), and the time disclosure.
- **Filtering is client-side.** Every marker ships in the DOM; the scrubber and
  chips add and remove Leaflet layers. No server round-trip.
- The three empty states, told apart: nothing in range (reader's doing, one tap to
  undo) · one pin (no overlay at all — one pin is a legitimate map) · nothing on
  the trip has a location (the only case that earns a real interruption).
- Full-bleed layout: floating chrome as a **sibling** of the map inside a
  `position: relative` wrapper, `pointer-events: none` on the layer and `auto` on
  the controls. Leaflet's own zoom control moves out of the top-left corner.
  `scrollWheelZoom` goes **on** — it is currently off, which feels dead full-page.
- Events: delete the List/Map toggle and map view; add "View on map".

**One thing the design did not survive contact with:** it assumes a 3–10 day trip,
and the scrubber divided its track evenly however many days there were. A 35-day
trip gave 8px per cell. The cells now have a minimum size and the track scrolls,
which keeps one interaction model for every trip length. If trips get long enough
that scrolling 40 cells is itself the problem, grouping by week is the next move —
not yet worth building.

**A later pass replaced the scrubber's cell with the shared day-strip language**
(weekday letters, hatched weekends, today's underbar, month seams and a month
rail), extracted `TripHome#strip_days` as the spine both strips lay out from, and
brought the Events coverage strip onto it — including thinning its dense numbers
to anchors rather than dropping them all. See DESIGN_SYSTEM's *day-strip
language*.

**Landed as planned, with two things worth knowing.** The `view-switch` Stimulus
controller is gone — Events was its only user. And the epoch conversion has a trap
in it that cost real time: see *"A Float cannot hold end-of-day"* in
[UI_PATTERNS.md](../UI_PATTERNS.md).

### Phase 2 — the list ✅ shipped
- Desktop: a floating rail over the right edge, dismissible to a "Show list · N"
  chip, so hiding it gives the map full width rather than leaving dead space.
- Phone: the same list as the scrubber sheet's second position — one surface at
  two heights, not a second control competing for the map.
- **The row the map cannot draw:** items in range with **no coordinates** get a
  dashed row — "3 in range have no location". This is the reason the list exists.
  A filter that silently drops uncoordinated items is how people stop trusting it.

### Phase 3 — clustering ✅ shipped
- **Hand-rolled, not `leaflet.markercluster`.** The plugin's value is quadtree
  performance at thousands of markers; a trip has tens. Its costs are real: it is
  UMD expecting a global `L` while ours is an ES module on importmap, and its
  stock CSS carries hardcoded colours that would fight seven themes.
- Screen-space grouping (two things 40m apart are one dot at city zoom and
  separate at street zoom), a white disc with the count ringed by the colours of
  what is inside it, and **spidering rather than zooming** — zoom cannot separate
  identical coordinates.
- Truly identical coordinates stack into one popup listing each item with its own
  detail link and directions.
- Ship phases 1–2 first and find out whether clustering is actually annoying at
  real trip sizes before building it.

## Not in scope

- The **"Nudge"** button from the travel design (unrelated; still needs a decision
  about who may nudge whom).
- Any change to how locations are geocoded or how pins link to detail sheets.
