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
so the sidebar, hero and member rail never unload; opening the same URL directly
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
    (`this.dialog`), rather than a second cross-element selector. `shared/_modal` carries an inert `[data-sheet-back]` button in its
    header; the gallery controller unhides it and wires its click, because it
    sits outside the controller's own element. Esc in the pane steps back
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

## Chat

Messages render as bubbles. A message is rendered **once and broadcast to every
participant**, so per-reader styling can't happen server-side (see Gotchas) — the
`own-message` controller adds `.is-own` client-side by comparing a
`current-user-id` meta tag.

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
- **A Stimulus action can only bind to the controller's own subtree.** The detail
  sheet's back button lives in `shared/_modal`'s header, which is a *sibling* of
  the body the gallery controller is mounted in — `data-action="sheet-gallery#back"`
  there silently does nothing. Reach it in `connect()`
  (`this.element.closest("dialog").querySelector(…)`) and add/remove the listener
  yourself. The alternative — putting the controller on the dialog — would apply
  it to every modal in the app.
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
- **Masks beat coloured SVGs** for anything tinted by a token: `.app-check`'s tick
  is a mask filled with `--on-accent`, because some themes (sunset) need a *dark*
  tick on a light accent.

- **`fields_for` appends its hidden `id` AFTER the block**, so if a nested-fields
  partial's root element *is* the row, the id lands **outside** it. Anything that
  inspects the row (a remove button deciding saved-vs-new) then can't see it, and
  the orphaned id submits alone — with no other attributes, `reject_if` silently
  discards the change and the record survives. Pass `include_id: false` and render
  `f.hidden_field :id` inside the row yourself. Cost lines shipped broken this way.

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
