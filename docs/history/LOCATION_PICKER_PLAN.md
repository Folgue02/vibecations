# Location picker — phased plan

> **History.** All phases shipped. What a location *is* now lives in
> [`../DOMAIN.md`](../DOMAIN.md); how the field is built lives in
> [`../DESIGN_SYSTEM.md`](../DESIGN_SYSTEM.md) and [`../CODE_MAP.md`](../CODE_MAP.md).
> This is the reasoning that got us there — **not** current truth.

Imported from the `Location Picker.dc.html` design pass. A location can now be
**pointed at**, not only named — for the trailhead, the meeting spot, the
restaurant whose name nobody remembers.

## The ruling everything else follows from

**The label and the location stop being the same slot.**

Today one text field holds both, which is *why* typing has to destroy the
coordinates (`location_autocomplete_controller#search` calls `clearCoordinates`).
The columns were always separate — `location` / `latitude` / `longitude` — so this
is a behaviour change, not a migration. Split them in the interface and every
awkward question answers itself:

| Question | Answer |
|---|---|
| What goes in the text field after a pin? | **Nothing.** A pin never writes in the field. |
| What if they then edit the text? | Nothing happens to the pin. Editing text is **relabelling**, not re-locating. |
| How do you clear one without the other? | Two objects, two clears — see below. |
| How does a pinned entry read vs. free text? | By **structure**: a pinned row, or a dashed "text only" frame. |

The one destructive path stays destructive on purpose: **accepting a different
autocomplete suggestion replaces text and pin together**, because that is a
deliberate re-decision of both.

## Fixed across all four fields

- **A pin never autofills the text.** Reverse geocoding is *offered* as a chip you
  accept ("Name it 'Rua do Norte 42'?"), never text that appears on its own.
- **Text edits never drop a pin.**
- **The pinned row and its two clears are identical everywhere.**
- **Picker pin vs. trip pin: same family, opposite fill.** Hollow ring with a
  crosshair means *being decided*; filled with an emoji means *exists* (the Map
  tab's pins). A picker pin must never be readable as a trip pin, in either theme.
- **Commit is always a button.** Tapping the map moves the crosshair; it never
  decides. "Use this spot".

## Free to vary per form

- **Panel height** — activity 238px, stay 280px (an address deserves more
  context), travel 150px each because two exist on one screen. Never below 140px.
- **Where the map opens** — activity on its parent place or the trip; stay on the
  trip's city; departure on the arrival pin.
- **The field's own label** — "Location", "Address", "Place". The chip, the row
  and the pin never change wording between forms.
- **Panel vs. step** is a decision of *viewport*, not of form: below the sheet
  breakpoint every field becomes a step.

## Clearing — two objects, two clears

| Action | Result |
|---|---|
| **×** on the pinned row | Pin goes, text stays. The row collapses to the dashed "text only" frame, saying in place that it left the map. |
| **×** in the field | Text goes, pin stays. The row falls back to its own caption. |
| Both | The plain untouched field. No confirm for either — both are one tap to redo. |

## Phases

### Phase 1 — the field becomes a component, and gains a pin ✅ shipped
- **Extract `maps/_location_field`**, rendered by all four usages (activity/place,
  stay, travel arrival, travel departure). Today each form hand-rolls the markup;
  a picker in four hand-rolled copies is four places to get it wrong.
- **Stop text edits clearing coordinates.** This is the ruling, and it is one
  deleted line plus everything that then becomes possible.
- The **pinned row** (caption, coordinates, Move, ×) and the dashed **text-only**
  row. Four states: pinned-from-search · pinned-unnamed · pinned-then-named ·
  text-only.
- The **picker**: a panel under the field on desktop that pushes the form down;
  the whole sheet as a **step** on a phone. Centre reticle, tap to move it,
  "Use this spot" to commit, Cancel to abandon.
- Caption without reverse geocoding yet: "Pinned here · 38.7127, −9.1393".

### Phase 2 — the nearest street ✅ shipped
- `Geocoding.reverse(lat, lng)` on `Base` / `Photon` / `Stub`, and a `reverse`
  action on `GeocodeController` (cached, auth-only, same as `#index`).
- The "Nearest street · …" caption under the map, and the **"Name it '…'?"** chip
  the reader accepts or ignores.

### Phase 3 — travel, and the polish ✅ shipped
- Opening one panel closes the other: the two-fields-on-one-screen constraint
  becomes the rule.
- Departure **seeds its map from the arrival pin** (leaving from where you landed
  is the common case), with the arrival pin visible in cyan for reference.
- Per-form heights and seed points.

## Not in scope

- A real map **thumbnail** in the pinned row. The design draws one; a per-row
  static image is a MapTiler Static API request per row, which is a cost and a
  rate-limit decision, not a design one. Phase 1 uses a styled placeholder with
  the pin drawn on it.
- Changing what the geocoder is, or how pins reach the Map tab.
