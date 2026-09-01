# Design system

How Vibecations looks and why. Read this before touching any view or stylesheet.
The behaviour spec lives in [DOMAIN.md](DOMAIN.md); the implementation patterns
in [UI_PATTERNS.md](UI_PATTERNS.md).

## The vision

**Bold, immersive, travel-magazine** (Airbnb-ish), **phone-first**. The app is a
quiet guide: *"you gather, I guide"*. Content is the hero — chrome recedes.

Decisions already made. Don't relitigate them without a reason:

- **Type** — one self-hosted family, **Plus Jakarta Sans**, in `public/fonts/`.
  Display type is the same face pushed **heavy and tight** — `.font-display` sets
  weight **800** at **-0.03em** — rather than a second family; it reads denser and
  more compact, and it's the treatment the travel card's dates already used. Body
  text inherits `--font-body`. Both variables still exist (`--font-display` /
  `--font-body`) and currently resolve to the same stack.
  - `.font-display` sets the **weight itself**, and the rule is **unlayered**, so
    it beats Tailwind's layered `font-bold` / `font-semibold` utilities. Adding
    one of those next to `.font-display` does nothing — change the class.
  - There was a second display face (**Sora**) until this pass; it and its three
    `.woff2` files are gone. Don't reintroduce a `font-family` at a call site.
- **Type scale** — Tailwind's own steps, **8% larger**, set once in the `@theme`
  block at the top of `application.css`. The app leans small (285 of the size
  utilities in the views are `text-sm` or `text-xs`), so the scale itself is the
  lever; sizes edited at call sites drift apart within a week. Line heights scale
  with it, **spacing does not** — the layout holds still and only the type grows.
  Change the factor there, in one place, and never compensate at a call site.
- **Nav** — desktop **top bar** (global) + **left section sidebar** (per-trip) +
  **right members rail**; mobile a **contextual bottom bar**
  (Events · Stays · Travel · Chat · More).
- **Trip page** — a full-bleed **hero** with the photo bleeding to the edges and
  dissolving into the page; sections are a sidebar, not tabs. The hero lives on
  the **Home** panel only — every other section keeps trip identity in a compact
  control (sticky bar on mobile, the sidebar's trip block on desktop).
- **Imagery** is reserved for the **hero**, **stays** and **dashboard cards**.
  Everywhere else is type + tokens.
- **Uploads are sized in the browser, once, and that file serves every screen.**
  There is no image processor (see CLAUDE.md), so Active Storage can't make
  variants: `crop_upload` re-encodes to WebP at a cap and the result is what a
  phone and a 27" display both download. The caps are therefore a deliberate
  trade, not a default — the two wide banners (trip hero `2400×800`, stay cover
  `2400×686`) are set so a desktop-width banner still has pixels on a 2× screen:
  measured, the hero renders ~1360px at a 1920 window, i.e. 2720 device pixels,
  and the old 1600 cap visibly pixelated. Quality is `0.8` rather than `0.85`,
  because more pixels slightly softer beats fewer pixels sharper, and it gives
  back some of the bytes. **Raising a cap costs everyone bytes** — measure before
  you do, and don't raise the gallery/avatar caps to match without a reason.
- **Motion is feedback for something you did**, never decoration: a tab
  cross-fades (0.16s, via the View Transitions API the theme switcher already
  uses), a day slides open (0.22s, `grid-template-rows: 0fr → 1fr`, because
  `height: auto` can't be transitioned). Anything that changes many elements at
  once is instant. Everything respects `prefers-reduced-motion`.
- **Forms** are **floating-label** fields inside **modals / bottom-sheets**.
- **Map** is its own section, and there the map *is* the page: full-bleed, with
  every control floating over it. (It was a List/Map toggle inside Events until
  the `Trip Map` design pass — see docs/history/MAP_TAB_PLAN.md.) On phones it lives in
  the **More** sheet rather than taking a bottom-bar slot, a deliberate call
  against the designer's advice; Events' "View on map" link is its other door.

## The styling contract

**Never hardcode a colour.** Every theme (`light`, `dark`, `sakura`,
`dark_sakura`, `tropical`, `deep_sea`, `sunset`) defines the same token set in
`app/assets/tailwind/application.css`, selected by `[data-theme]` on `<html>`:

```
--bg-base --app-bg --text --muted --surface --surface-border
--field --field-border --accent --accent-hover --on-accent
--success --warning --danger
```

Two non-colour tokens live in `:root` alongside them: `--app-header-row` (the
top bar's height, applied by `.app-topbar-row`) and `--app-header-h`
(`= row + its 1px border`). Four things derive from `--app-header-h`: the sticky
trip bar's `top`, both trip-page rails (`lg:top-(--app-header-h)` +
`lg:h-[calc(100vh-var(--app-header-h))]`) and the layout's `<main>` min-height.
Changing the header's height moves those four — it is **not** yet true of every
header-relative offset in the app (`settings/_nav`'s `md:top-20` is still a
literal), so convert as you touch them. The hero overlay's `top-14` is
**not** one of these — it insets the overlay from the top of the *hero*, which
happens to be the same number by coincidence.

Views style themselves through **semantic component classes**, not raw utilities:

| Class | Use |
|---|---|
| `app-card` | the standard frosted surface (border + blur + radius) |
| `app-surface` | bare surface colour + blur, **no** border/radius — for insets and nested blocks that set their own shape |
| `app-divide` | hairline separators between list rows (pair with `overflow-hidden` inside `app-card`) |
| `app-field`, `float-field` / `float-label` / `float-input` | inputs |
| `app-check` | checkboxes |
| `btn-sheet` (+ `-compact`) | sheet-footer actions — deliberately off the normal button scale; `-compact` hugs its label so the primary action dominates |
| `btn` + `btn-primary` / `btn-ghost` / `btn-muted` / `btn-danger` | buttons |
| `chip`, `chip-accent`, `price-tag`, `suggestion-chip`, `role-badge`, `nav-count` | small labels |
| `trip-card`, `trip-card-scrim` | dashboard trip cards |
| `trip-hero`, `trip-hero-scrim`, `trip-hero-fallback`, `hero-chip` (+ `-solid` / `-dashed`), `hero-btn` | the trip hero (Home only) |
| `trip-bar` + `trip-bar-pill` / `trip-bar-home`, `trip-block` + `trip-block-home`, and the shared `trip-thumb` / `trip-id-name` / `trip-id-phase` / `trip-id-dot` | the compact trip identity controls — the sticky mobile bar and the desktop sidebar block, both links to Home |
| `trip-main`, `trip-panels`, `chat-panel`, `chat-embedded` | the trip page's main column and its panel wrapper. `trip-main` owns the bottom padding that clears the mobile tab bar (a `pb-*` utility would outrank the rule that drops it). While `chat-panel` is the open panel the three become a flex column so `chat-embedded` — the conversation card — fills the screen; every other tab is untouched, because the rules are guarded by `:has()`. |
| `bubble`, `bubble-other`, `msg` (+ `.is-first` / `.is-last` / `.is-own` / `.is-revealed`), `msg-body`, `msg-avatar`, `msg-author-line`, `msg-line`, `msg-time`, `system-row`, `system-line`, `chat-day` | chat |
| `profile-cover`, `stat-tile`, `avatar-ring` | profiles + avatar stacks |
| `toolbar`, `toolbar-divider`, `segmented`, `section-link`, `bottom-tab`, `app-topbar` / `app-topbar-row` | chrome |
| `text-app-muted` / `text-app-success` / `text-app-warning` | text colour |
| `link-accent` / `link-nav` / `link-danger` | links by intent |
| `app-modal` (+ `app-modal-plain`), `form-modal` | dialogs — see [UI_PATTERNS.md](UI_PATTERNS.md) |
| `sheet-grabber`, `sheet-tile` (+ `sheet-tile-round`), `sheet-kind`, `sheet-banner` (+ `sheet-banner-danger`), `facts-card`, `facts-row`, `form-sheet-foot`, `btn-sheet` (+ `btn-sheet-form`), `chip-add`, `polarity-dot` | the event/stay detail sheet |
| `menu-panel`, `icon-btn` | dropdown surfaces and bare icon buttons |
| `act-tile`, `banner-gradient`, `mention`, `vibe-chip` | activity tiles, photo-less banners, @mentions, profile tags |
| `caps-label` | small-caps section label (the generic twin of `sheet-kind`) |
| `money-figure` (+ `-sm`, `-minor`), `app-card-accent`, `meter` / `meter-fill` (+ `-warning` / `-success` / `-thin`), `card-pill`, `amount-field` / `amount-prefix` / `amount-input`, `preset-chip` | the finances panel and its overlay (the meter is also the trip sidebar's budget glance — one owner for the clamping rule) |
| `home-grid` + `home-half`, `home-card`, `axis` / `axis-mark` (+ `-funds`) / `axis-key` (+ `-funds`) | the trip Home panel's card grid and its money bar |
| `cov` (+ `[data-cov-density]`), `cov-wrap`, `cov-strip`, `cov-day`, `cov-night` (+ `is-covered` / `is-uncovered` / `is-none`), `cov-act` (+ `is-filled`), `cov-dot`, `cov-num`, `cov-month`, `cov-pop`, `cov-legend` / `cov-key` / `cov-swatch`, `cov-panel` / `cov-close`, `cov-date`, `cov-stay`, `cov-items` / `cov-time` / `cov-emoji`, `cov-empty`, `cov-link` | the coverage strip (Home + Events) |

Buttons take a `btn-sm` modifier. The full set — including internal sub-parts not
listed here (`form-sheet-body`, `hero-overlay`, `trip-card-media`, …) — lives in
`app/assets/tailwind/application.css`, grouped under comment headers. **That file
is the source of truth; skim it before inventing a class.**

If you need a colour, use a token. If you need a new visual, add a component
class — don't inline hex.

### The only sanctioned exceptions

1. **Hero chrome** (`.trip-hero-scrim`, `.hero-chip` and its `-solid` /
   `-dashed` variants, `.hero-btn`) is deliberately theme-neutral: it's light
   text over photography, and reads the same in every theme. `-solid` is the
   pace chip (a white pill, so the countdown carries), `-dashed` the "add a
   cover photo" invitation.
2. **`.btn-sheet` is off the button scale, on purpose.** The detail sheet's
   footer buttons (Edit / Remove, Approve / Edit / Reject) are ~46px tall,
   `1rem`-rounded, and split the footer's width equally — bigger than `.btn` and
   far bigger than `.btn-sm`. A sheet footer is a *primary touch target*,
   especially on a phone where it sits over the home indicator. Don't "fix" it
   back to `btn-sm`. Colour still comes from the normal variants
   (`btn btn-muted btn-sheet`); a `button_to` needs `form_class:
   "button_to btn-sheet-form"`, because the `<form>` is the actual flex child.
3. **Chat geometry is its own scale, and reviewed as such.** Don't normalise it:
   - **The time slot follows its bubble** — it is the last flex child of
     `.msg-line`, so it sits wherever that bubble ends, not in a fixed column.
     A fixed column at the 58% cap would strand a one-word bubble's time half a
     row away from it. The property being protected is that the slot is *always
     in flow* and only its `opacity` changes, so revealing a time never moves
     anything; that survives here, and this was reviewed and approved.
   - **One cap, one width.** `.bubble` is `max-width: 58%` (76% under 640px) of
     `.msg-body`. The avatar column is therefore reserved on **both** sides —
     `.msg.is-own .msg-avatar` is `visibility: hidden`, never `display: none`,
     because removing it widens the box the percentage resolves against and your
     own bubbles come out ~7% wider than everyone else's. The cost is that own
     bubbles stop an avatar's width short of the right edge; that is the
     deliberate trade, and it is symmetric with the received side.
   - **Spacing scale: 20 / 3 / 18 / 22px**, not the Tailwind scale — 20 between
     blocks, 3 between bubbles inside one, 18 around a system line, 22 above a
     day divider. Gaps are the only separator; there are no rules between
     messages. `#messages` deliberately has no `space-y-*`.
   - **One layout for hover and touch.** There is no `@media (hover: none)`
     branch; a phone gets the same in-flow time slot, revealed by a tap instead
     of a hover.
4. **The large-figure style (`.money-figure`) states one number at display
   size.** Major units big in the display face, minor units
   (`.money-figure-minor`) at 0.55em and muted, so the eye lands on the amount
   rather than the cents; `.money-figure-sm` is the supporting size for a second,
   subordinate number on the same page. It is a reusable rule, currently trialled
   on the finances panel only — one primary figure per card, at most one `-sm`
   beside it. **Never pair it with a text-size utility**: Tailwind utilities
   outrank the component layer and would silently win (see UI_PATTERNS gotchas).
5. **The finance overlay's amount field is not a floating-label field.** It is a
   `.amount-field` — a display-size `.amount-input` with the trip's currency
   symbol as an `.amount-prefix` — because the sheet exists to capture exactly
   one number, and the title above it already says which. A floating label would
   force that number down to body size and make the sheet read like a form with
   one lonely row. Every *other* field in the app keeps the floating label.
6. **The trip bar is opaque, not frosted.** Most "frosted" surfaces here aren't
   blurred in Chrome at all — writing the `-webkit-backdrop-filter` alias by hand
   makes the build drop the real property (see UI_PATTERNS gotchas). Everywhere
   else that is invisible, because those surfaces have an opaque layer beneath
   them; the trip bar has the page scrolling directly under it, so it takes the
   opaque `linear-gradient(var(--surface), var(--surface)), var(--bg-base)`
   stack `.app-topbar` uses and asks for no blur. Keep it opaque even once the
   blur is fixed app-wide: a sticky strip over live content wants a hard edge.
7. **The phase dot uses tokens, `VACATION_STATUS_META[:color]` doesn't.** The dot
   in the trip bar / sidebar block reads its colour from
   `VacationsHelper::VACATION_PHASE_TOKEN` (`--warning` / `--accent` /
   `--success` / `--muted`). The older `:color` hex on `VACATION_STATUS_META`
   still drives `vacation_status_badge` and the hero chip, which sit on
   theme-neutral chrome. New surfaces should take the token.
8. **Home's grid is declared in CSS, never with grid utilities.** `.home-grid`
   is six columns on desktop and one on a phone, and its children span the full
   row unless they carry `.home-half`. A `lg:col-span-3` utility on a card would
   outrank the class (see UI_PATTERNS gotchas) and the collapse to one column
   would stop working. It also sets `grid-auto-flow: dense` on purpose: a wide
   card that can't fit beside a half card leaves a gap, and dense packing lets a
   later half card backfill it — which is what keeps a sparse trip from reading
   as a page full of holes. The visual order can therefore differ from the DOM
   order by at most "a small card moved up one row"; that is accepted.
9. **The money bar composes `.meter`, it doesn't replace it.** Home's one-bar
   money card is `.axis` (a positioned wrapper) around the ordinary
   `.meter` / `.meter-fill`, plus `.axis-mark` ticks. A tick carries its position
   as an inline **`--at` custom property**, and insets itself by that same
   fraction of its own width (`translateX(calc(-1 * var(--at)))`) so a mark at
   either end tucks inside the track instead of half-overhanging its rounded cap.
   That transform looks removable and is not — and don't reach for
   `[style*="left: 100%"]` to special-case the ends, because the view emits a
   rounded float (`100.0%`) and such a selector silently never fires. The track,
   the fill and the clamping rule keep their one owner; only the marks are new. `.axis-key` is the mark's twin in the line
   beneath, so a tick can be named without crowding labels onto the bar.
10. **The coverage strip never distinguishes a state by colour alone.** Covered
   is `--accent` and the uncovered hole is a `--danger` tint, but in `sunset`
   those two tokens are both warm (coral vs rose) and nearly indistinguishable
   — so the *shape* is what carries it: filled-and-solid versus hollow-and-
   dashed, in both tracks. Don't "tidy" the dashed borders away, and don't
   reach for a literal red to force the contrast; the strip has to read in
   seven palettes.
11. **Density is one attribute, not a JS measurement.** `.cov[data-cov-density]`
   is set server-side from `TripHome#coverage_density`, and every size that
   changes with it is a CSS rule scoped to `.cov-strip` — scoped on purpose,
   because the legend's swatches reuse the real `.cov-night` / `.cov-act`
   classes and would otherwise resize with the strip. At the dense density the
   grid gains fixed **spacer tracks** between weeks (`TripHome#coverage_columns`)
   and every column carries an explicit `grid-column`, which is what lets the
   month rule share the same grid and line up exactly. Day numbers are hidden
   there, never dropped from the markup.
12. **`.home-card`'s hover lift is scoped to `a.home-card`.** Plan coverage is
   the one Home card that isn't a link — it holds a strip of selectable days,
   and buttons can't live inside an anchor — and a surface that lifts under the
   cursor without going anywhere is a lie.
13. **"What you can do" renders when it is empty, and adds no classes.** Every
   other Home card is absent rather than empty; this one states "You're all
   set." as a real state, because emptying itself is the point of the block.
   It's built entirely from existing pieces — `.app-card` + `.home-half`,
   `.caps-label`, `.app-divide` rows, `.nav-count` for a count, `link-nav` for
   the dismiss control — deliberately, so it reads as one of the cards rather
   than a new species. One row (the invite one) **keeps its text at every width
   but loses its link above `lg`**: the members panel is `lg:hidden` too and the
   tabs controller heals a link naming it straight back to Home, so a wide screen
   would get a dead control. Hiding the row instead would mean a desktop reader is
   never told the thing at all, and the block's content would differ by viewport
   width — which nothing else on Home does. Above `lg` it gains a hint naming the
   control that *is* there (the rail's "Add").
14. **Map kind colours** — `--kind-place`, `--kind-activity`, `--kind-stay` — are
   theme-neutral because they must match the Leaflet pins. They're defined once
   in `:root` and **kept in sync with `MapsHelper`**, which needs the raw values
   server-side to build marker payloads. The detail sheet's `.sheet-tile` reuses
   them, so an item's tile, its pin and the map legend all read as one thing.

Anything else with a hex in it is a bug. To check:

```bash
grep -rn "#[0-9a-fA-F]\{6\}" app/views | grep -v "rgba\|hero\|_theme_icon"
grep -rn "text-emerald\|bg-red-[0-9]\|text-amber" app/views   # literal Tailwind colours
```

## The travel card (`.tp-*`)

The Arrivals & departures tab has its own small family, because a boarding pass
has to survive not having a journey on it:

| Class | What it is |
|---|---|
| `.tp-perf` / `.tp-perf-line` / `.tp-perf-glyph` | The perforation. Two dashed segments with the plane in the **real gap** between them — never a background-masked line, which breaks on a translucent surface. Runs across the card while the legs stack, down it from `sm`, and the glyph turns with it. |
| `.tp-none` / `.tp-none-icon` | An answered *"no journey"* — accent-tinted and solid, given the same weight a date has. |
| `.tp-blank` | Silence — dashed, italic, muted, with a `min-height` so a blank leg sits level with the full leg opposite instead of hugging the corner. |
| `.tp-mode` / `.tp-mode-live` | Mode and reference in one chip. Muted by default; `-live` lights it in the accent only when it carries a matchable number. |
| `.tp-date` | The big date on a leg. |
| `.tp-seg` / `.tp-pick` / `.tp-leg` | The form's per-leg Travelling ↔ no-journey switch, the mode picker, and the block that holds one leg. Both controls are **styled labels over `sr-only` radios** — no JS owns the checked state, so they work the moment the HTML lands. In tests, click the `<label>`, not the input. |

The two ways of being empty must never look alike: `.tp-none` is an *answer* and
`.tp-blank` is *silence*. The distinction is carried by **border style and font
style**, not hue, so it survives all seven themes.

## The day-strip language (`.strip-*`)

Two components draw the trip's days as a horizontal strip — the **Map tab's
scrubber** (a control: you tap it to pick a date range) and the **Events coverage
strip** (a diagnostic: you scan it for gaps). They share one cell so a weekend or
a month seam can't mean one thing in one place and another elsewhere. Both lay
out from `TripHome#strip_days`.

**The cell is four stacked slots, in this order, always:** month chip
(`.strip-cap`, 1st of a month only) · weekday letter (`.strip-weekday`) · day
number (`.strip-num`) · payload · today's underbar on the floor.

**Fixed by the language — don't vary these per component:**

- **Weekend = texture, never tone.** `[data-weekend]` gets a 135° hairline hatch.
  Both strips already spend contrast on *"outside the selected range"* and
  *"nothing here"*, so a darker weekend would be indistinguishable from an
  unselected weekday. A hatch is structure: it survives selection, dimming, all
  seven themes, and map tiles underneath.
- **Today = accent underbar + accent number**, at full strength regardless of
  selection. It is the one element exempt from range dimming.
- **Month start = extra gap + accent hairline + chip.** A month change is *felt*
  as a break before it is *read* as a word, so the seam carries it and the chip
  only confirms. The proportional month rail below is the slow read.
- **Every column keeps its day number.** A strip you can't count from is a
  texture, not a diagnostic. When there isn't room for all of a cell's identity,
  the *weekday letter* is what goes, and only on the days that aren't anchors —
  the 1st, Mondays, today (`StripDay#anchor?`).

**Free to vary:** the payload (a dot row on the scrubber; two stacked tracks —
night and activity — on the coverage strip) · cell width, gap and number size ·
the backing · what "selected" means · week-grouping gaps (coverage only).

**Both strips scroll past their floor.** The imported design had the coverage
strip compress instead, on the reasoning that a diagnostic should be taken in
whole — but at 35 days that meant 13px columns, and a night you cannot read is
not a diagnostic either. The whole-trip summary above it ("17 nights uncovered ·
30 days empty") carries the at-a-glance shape now. A scrolling coverage strip
**opens on today** when the trip is running, because its left edge is the start of
the trip, which is the least useful place to be mid-trip.

**Both tracks are grids, not flex rows** (`.strip-track`, and `.cov-strip`). The
month rail has to span exactly its own days, and it can only stay aligned while
the strip scrolls if the days and the rail sit in the same columns.
`grid-template-columns: repeat(N, minmax(floor, 1fr))` also does the density work
in one line: tracks share the width on a short trip and stop shrinking on a long
one. Without that floor a 35-day trip measured **8px** per cell on the scrubber
and **13px** on the coverage strip. The coverage floor is a CSS variable
(`--cov-cell`) so its three densities can each set their own; `TripHome#coverage_columns`
interpolates it into the grid template.

## The map tab (`.map-*`)

Chrome floating over a full-bleed map is a pattern the app has nowhere else, so
its rules live here:

| Class | What it is |
|---|---|
| `.map-panel` / `.map-stage` / `.map-canvas` | The full-height panel, its positioning context, and the Leaflet element filling it. Height is borrowed wholesale from the chat panel — a *definite* `height` on `.trip-main`, `dvh` not `vh`. Unlike chat, the bottom bar stays: you must be able to leave. |
| `.map-chrome` | The overlay layer. It covers the whole map, so it **must not take the pointer** — `pointer-events: none` on the layer, `auto` on its children. Getting this backwards makes the map undraggable. |
| `.map-float` | A floating control: the app's card language, but **opaque** — map tiles are busy at every zoom, and a see-through control reads as part of the map. Note `--surface` is itself translucent, so this stacks it over `--bg-base` rather than mixing toward transparent (see the UI_PATTERNS gotcha). |
| `.map-types` / `.map-type` | The merged legend-and-filter. `aria-pressed="false"` hollows the dot rather than greying the chip. |
| `.map-presets` / `.map-preset` | Range shortcuts, **under** the track rather than competing for its top line — they are shortcuts to what the cells already do. A chip is `aria-pressed` whenever the current range matches it, so hand-picking a preset's range lights it too. |
| `.map-scrubber` / `.map-days` / `.map-day` | The day cells. On phones the scrubber lifts clear of the floating tab bar. `flex: 1 0 0` + `min-width` is doing real work: the cells share the width on a short trip and scroll on a long one. Without the floor, a 35-day trip divides the track into **8px** cells — measured — which cannot render a two-digit day number or be tapped. |
| `.map-cluster` / `.map-cluster-count` / `.map-stack-row` | A crowd of pins as one disc: the count in the middle, ringed by a conic gradient of the members' own kind colours (built in the controller, since it depends on what is in the group). `.map-stack-row` separates the entries when several things at one address share a popup. |
| `.map-locate` / `.map-me` / `.map-leg` | The "where am I" button, the dot it drops (Leaflet draws the accuracy circle around it), and a route leg's distance label. |
| `.map-veil` / `.map-empty` | The dim + card shown **only** when the trip itself has nothing to draw. A filter that catches nothing deliberately gets no card — the type counts and "0 pins" already say so, and an interruption between the two taps of a range selection reports on the thing it is interrupting. |
| `.map-dock` | The bottom chrome (list, its chip, the scrubber). `display: contents` on desktop, so each child keeps the corner it was given; a **flex column** on a phone, where there is only one corner worth having. Its mobile rules are **over-qualified with `.map-chrome`** on purpose: they share specificity with each child's own `position: absolute`, so without that the winner would depend on source order and a reshuffle of the file would put the overlap back. |
| `.map-list` / `.map-row` / `.map-list-toggle` | The filtered list. Floats over the right edge on desktop (so hiding it returns the full width rather than leaving a dead column) and sits on the scrubber on a phone. It hugs its rows — a three-item list is a three-item card, not a full-height pane of frosted nothing. `.map-row-nowhere` is the dashed row for items with no coordinates. |

Two things that are easy to get wrong here:

- **`.trip-panels` carries its padding as a class, not as utilities**, so the Map
  panel can drop it and reach the column edges. A utility would outrank that rule
  (see the UI_PATTERNS gotcha).
- **The right edge is one column**, top to bottom: zoom, locate, then the list
  chip or the rail it opens into. Each starts below the last, so nothing moves out
  of anything else's way — and the locate button stays reachable with the rail
  open, which it would not be if the rail could cover it.
- **The route line and the day's leg labels take their colour from `--accent`,
  read at runtime** (`getComputedStyle`). Leaflet needs a literal colour, so this
  is how a canvas drawing stays theme-correct — and legible on both the light and
  the dark basemap.
- **Leaflet's zoom control is moved to the top-right** on this map only
  (`data-map-zoom-position-value`), because the type chips own the top-left corner
  where Leaflet puts it by default. It owns that corner outright: the list chip
  and the list rail both start *below* it, rather than anything shifting out of
  anything else's way.
- **The wheel pans, it doesn't zoom** (`data-map-wheel-value="pan"`, full-page map
  only). Leaflet's `scrollWheelZoom` maps *any* wheel event to zoom, which on a
  laptop trackpad means two-finger scrolling zooms and you cannot pan at all
  without click-dragging. Browsers deliver a trackpad **pinch** as a wheel event
  with `ctrlKey` set, which is the one flag that separates the gestures — so
  scroll pans and pinch zooms, about the pointer. Small maps inside cards keep
  the default (`"none"`): they must not eat the page's scroll.

## The location field (`.location-*`)

One component (`app/views/maps/_location_field.html.erb`) behind every location in
the app, so a picker exists once rather than in four hand-rolled copies.

| Class | What it is |
|---|---|
| `.location-field` / `.location-row` | The wrapper, and the text field beside its Map button. `.is-pinned` marks the whole field. |
| `.location-pick` / `.location-reticle` | The button, which reports the state as well as opening the panel: "Map" until something is pinned, "Pinned" after. |
| `.location-picker` / `-head` / `-foot` / `.location-map` | The panel. On desktop it expands under the field and **pushes the form down** — the field you are deciding stays where you left it. Below `lg` it becomes `position: fixed` over the sheet: a **step**, because an expanding panel inside a bottom sheet forces a choice between a useless map and a lost form. |
| `.location-suggest` | The "Name it …?" chip. Dashed, because it is an invitation and the one thing on the field that is safe to ignore entirely. |
| `.location-pinned` / `.location-textonly` / `.location-thumb` | What was decided, said by structure rather than colour. |

Two things that will bite:

- **The crosshair is CSS on `.location-map`, not a marker.** It is fixed dead
  centre and never moves — you move the world under it, so you are never aiming
  beneath your own finger, and the far corner is always reachable one-thumbed.
- **The mobile step paints on `--bg-base`, not `--surface`.** `--surface` is
  translucent, so a full-screen step built from it lets the form and the app
  header show straight through (see the UI_PATTERNS gotcha).

## The emoji field (`.emoji-*`)

| Class | What it is |
|---|---|
| `.emoji-input` | The open-ended slot. Deliberately looks like a *field* and not like the `.emoji-option` buttons beside it, or nothing says it can be typed into. |
| `.emoji-option` / `.emoji-active` | A quick pick, and the chosen one. |
| `.emoji-more` | The door to all of them — dashed, because it opens something rather than choosing. |
| `.emoji-panel` / `-head` / `.emoji-search` / `.emoji-grid` / `.emoji-group` | The full picker. Same panel-on-desktop, step-on-phone language as the location picker. The panel is opaque (`--surface` over `--bg-base`) so the sticky `.emoji-group` heading has an exact colour to match: it bleeds the grid's full width and fades out at its foot, so rows dissolve under it rather than being cut by an edge. The head carries a second fade overhanging the grid, which is what covers the edge while Firefox's async scrolling is moving the sticky heading. All three are load-bearing — see the UI_PATTERNS gotchas on translucent tokens and sticky headings. |

## The phone's bottom bar (`.bottom-tab-*`)

`.bottom-tab` is a two-line slot (icon over label). An unread count rides the
icon — `.bottom-tab-icon` is the positioning context, `.nav-count` inside it the
bubble — rather than taking a third line, which would make the bar taller on the
smallest screens it exists for. It carries **no ring**: the bar is painted from
`--surface` in most themes and from `--chrome` in sakura_night, so a ring has no
single colour it could be. The bubble clears the glyph by position instead.

## The place selector (`.place-select-*`)

One component (`app/views/events/_place_select.html.erb` +
`place_select_controller.js`) behind the activity form's **"Part of a place"**
field. It replaced a native `<select>`, which can show a name and nothing else —
not the emoji, not the dates that tell two segments apart.

| Class | What it is |
|---|---|
| `.place-select` | The field. It *is* a `.float-field`, so it reads as one of the form's own rows; `.is-open` and `.is-disabled` are its states. |
| `.place-select-btn` / `-tile` / `-value` / `-name` / `-when` / `-caret` | The closed field: emoji tile, name on one truncating line, dates on a muted line that never truncates, and the chevron that rotates when open. |
| `.place-select-list` / `-scroll` / `-option` / `-check` | The list. `.is-none` is the pinned "— Not in a place —" row; the rest scroll under it, capped at `18.5rem`. |

Three things that will bite:

- **The field and the list are one shape, not two.** Open, the field squares off
  its bottom corners and fades its bottom border, and the list continues from that
  edge with `left/right: -1.5px` so the two 1.5px strokes are a single line. Change
  one border width and you must change the other.
- **The list is opaque (`--field` over `--bg-base`).** `--field` is translucent in
  several themes, and the form rows underneath showed straight through it — the
  same trap as `--surface` (see the UI_PATTERNS gotcha).
- **The check marks the *selected* row; the inset bar marks the *focused* one.**
  While arrowing through the list they are different rows, which is the whole
  point — `[data-focused]` is set by the controller, not by `:focus`, because
  focus stays on the button (`aria-activedescendant`).

## Text on a surface (`--text-on-surface`)

Every theme but one has a page and its surfaces on the same side of light/dark,
so a single `--text` serves both. **`sakura_night` inverts**: a dark page
(`#202225`) carrying pale pink cards (`#ffdae7`).

`--text` is read ~90 times, nearly all of it inside a card, sheet or field. So
rather than touch every call site, the surfaces **re-declare the variable** and
every descendant already reading `var(--text)` picks up the right value:

```css
[data-theme="sakura_night"] :is(.app-card, .app-surface, .app-topbar, …) {
  --text: var(--text-on-surface);
  --muted: var(--muted-on-surface);
  color-scheme: light;   /* native selects/date pickers, see below */
}
```

Two things to know before touching it:

- **The rule is scoped to that theme on purpose.** A global version would need a
  fallback that reads `--text` while defining it — a cycle, which CSS resolves by
  discarding both. Keep it scoped.
- **`color-scheme: light` on the surfaces is load-bearing.** The theme declares
  `color-scheme: dark` for the page, which also tells the browser to paint native
  controls dark — a `<select>` or date picker on a pale petal came out charcoal
  until each surface said otherwise for itself.

Leaflet's own chrome counts as well: the **zoom buttons**
(`.leaflet-control-zoom a`) are restyled into the app's floating-control language
and are in that list too.

The **map pin popup** (`.pin`) is a surface too — it is in that list, and it
sets `color: var(--text)` itself so it reads the re-declared value rather than
inheriting the page's.

**Nested surfaces need the page value back.** A `<dialog>` is painted with
`--bg-base`, but it is *rendered inside* whatever card owns it, so it inherits
that card's dark petal text and disappears against its own dark background. The
theme therefore names the page values (`--text-on-page`, `--muted-on-page`) and
`.app-modal` restores them — a separate name, because `--text: var(--text)` is
the cycle described above.

**If you add a new surface class, add it to that selector list**, or its text
will stay page-coloured and vanish into the card. The list is every selector
painted with `--surface` or `--field`, minus the chrome — re-derive it with
`grep 'var(--surface)\|var(--field)' application.css`. That includes ones whose
tint hides the fact: the flash banners mix a status colour *into* `--surface`,
so a success toast is a pale green petal and needs petal text like any other.

## People rows (`.person-row`)

One row is one person and one tap target. Used on People (conversations and
friends) and in the Inbox's mentions group.

- **The whole row is the action.** A friend row *is* "message them"; profile and
  remove sit behind `.person-more`, because three buttons per row is three ways
  to miss on a phone.
- **Unread is weight plus a dot, never a count** — on a two-person conversation
  the number is noise; what matters is that someone is waiting.
- `.person-name` takes the room and ellipsises; `.person-when` never shrinks and
  never wraps. Display names are often a full email address.
- **A list holding a `.person-more` menu must not be `overflow-hidden`.** The
  dropdown is positioned inside the row, and a clipped dropdown is *invisible*,
  not merely cut off — `.person-row-wrap:first-child/:last-child` round the ends
  instead.

## Deliberate inconsistencies

These look like misses but are choices — leave them alone unless asked:

- The **chat composer**, **cost-line rows** and the **member search box** keep
  plain `app-field` styling. They're dense repeating or single-purpose controls,
  not labelled form fields; floating labels would make them tall and cramped.
- **`vacation_settings/edit`** uses a settings-row pattern (bold title +
  description + control). A floating label would duplicate the title.
- **Nested cards** (travel tickets, preplan proposal/vision cards) use
  `rounded-xl` rather than `.app-card`'s larger radius, so nesting reads clearly.
  `.facts-card` follows the same rule and is **border-only** — it sits inside a
  sheet that is already an opaque surface, so a second frosted layer would only
  muddy it.
- The **landing page** (`app/views/pages/home`) is intentionally *not* restyled
  yet — it's parked for a future pass.
- The **travel form keeps `float_field`** for its date/time/reference/place/note
  inputs, although the imported design drew small-caps labels above each field.
  Importing that would have put a second form idiom in the app for one modal. The
  design's *structure* — the per-leg switch, the mode picker, the mode-named
  reference field — is implemented in full.
- The **travel card and members rail use `icon()` glyphs**, not the design's
  literal `➤ ⌂ ∞ ?` characters, which render unevenly across platforms and bypass
  the `ICONS` map. `⌂` and `∞` are also collapsed into one `:home` icon: *"Already
  there"* and *"Not leaving"* are already told apart by their words, and `∞` reads
  as *staying* to nobody who hasn't been told.

## Adding a theme

1. Add a `[data-theme="name"]` block in `application.css` defining **every**
   token (copy an existing block; a missing token silently inherits and breaks).
2. Add the name to `User::THEMES` and `ApplicationHelper::THEME_META`.
3. Add a branch to `app/views/settings/_theme_icon.html.erb`.
4. Screenshot the trip page in it — the hero, a form modal, and a checked
   `.app-check` (dark `--on-accent` themes are where things break).
