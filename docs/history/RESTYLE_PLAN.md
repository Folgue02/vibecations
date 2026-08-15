# Restyle plan — "bold & immersive"

> **History.** This restyle is complete. The decisions live on in
> [`../DESIGN_SYSTEM.md`](../DESIGN_SYSTEM.md); this is the roadmap that got us there.

The living roadmap for the UI restyle. `DOMAIN.md` stays the behaviour spec; this
file tracks the *visual* redesign — what's decided, what's shipped, what's left.
Delete a checklist item when it's done (or move it under **Shipped**).

## Vision & locked decisions

A **bold, immersive, travel-magazine** aesthetic (Airbnb-ish), **phone-first**.
The through-line: *"you gather, I guide"* — the app quietly guides planning.

Decisions made together (don't relitigate without a reason):

- **Type** — self-hosted **Sora** (display) + **Plus Jakarta Sans** (body), woff2 in
  `public/fonts/`, exposed as `--font-display` / `--font-body`.
- **Colour** — theme tokens only; the immersive **hero chrome is the one sanctioned
  theme-neutral exception** (light text over photography), as are **map marker/legend
  colours** (must match the pins). No other raw hex.
- **Nav** — desktop **top bar** (global) + **left section sidebar** (per-trip);
  mobile **contextual bottom bar**: Events · Stays · Travel · Chat · More.
- **Trip page** — section sidebar (not tabs) on desktop; hero lives at the top of
  the content column; **members = avatar-stack in the hero** + right rail on desktop.
- **Map** — a **List/Map toggle inside Events**, not a separate section.
- **Imagery** — reserved for the **hero** and **stays**; everything else is type + tokens.
- **Forms** — **floating-label** fields inside **focused-overlay** modals / bottom-sheets.
- **Dropped** — the mood tag.
- **Cadence** — fully iterative: ship a slice, screenshot across themes, verify green.

## Workflow conventions for this effort

- Evolve the existing glass+token CSS, don't rebuild it.
- Every slice: `bin/rails tailwindcss:build`, screenshot **mobile + desktop across a
  couple of themes**, then `bin/rails test` + relevant `test/system` + `rubocop` green.
- Big mechanical passes may be delegated to a fork subagent, then reviewed hard
  (diff + screenshots + re-run tests) before accepting.
- Maintainer commits by hand — never commit.

## Shipped

- [x] **Fonts** — self-hosted Sora + Plus Jakarta Sans, `@font-face`, `--font-*` vars,
      `body`/`.font-display` wired up.
- [x] **Component CSS layer** — `.app-topbar`, `.section-link`, `.bottom-bar`/`.bottom-tab`,
      hero classes (`.trip-hero`, `.trip-hero-scrim`, `.trip-hero-fallback`, `.hero-chip`,
      `.hero-btn`), `.app-card`, `.act-tile`, `.chip`/`.chip-accent`, `.price-tag`,
      `.status-pill`, `.role-badge`, `.segmented`, `.float-field`/`.float-label`/`.float-input`,
      `.toolbar`/`.toolbar-divider`.
- [x] **Top bar** — full-width sticky navbar: gradient logo mark + Sora wordmark, pill nav,
      icon buttons, avatar pill, account menu preserved.
- [x] **App shell** — full-bleed layout mode (`content_for :full_bleed`) so the trip page
      renders edge-to-edge.
- [x] **Immersive hero** — full-bleed, stuck to the top, back button (replaces breadcrumbs),
      strong scrim that dissolves into the page, matching status/date pills, member avatars
      (bottom-right + larger on desktop, bottom-left on mobile).
- [x] **Itinerary & cards** — timeline, day segments, event card, stay card, event show page
      restyled to the new cards/tiles/chips; behaviours preserved.
- [x] **Map fold** — List/Map segmented toggle in Events; itinerary controls hidden in Map;
      dedicated legend toolbar with real coloured dots; `view-switch` Stimulus controller.

## Remaining

### 1. Forms — trip forms DONE, the rest outstanding
**Decided:** Turbo-Frame **modals** on desktop / **bottom-sheets** on mobile, with
**floating-label** fields.

Infrastructure (DONE): `shared/_modal` + `#modal` frame in the layout + `modal`
Stimulus controller + `.form-modal` CSS + morph meta;
`ApplicationController#respond_saved` (frame → close + `turbo_stream.refresh`, else
redirect) and `turbo_frame_request?` so new/edit are a **modal on click-through**
but a **full page on direct navigation**.

- [x] **Events**, **Stays**, **Edit vacation**, **Travel plans** — all open as
      modal/sheet, all converted to `.float-field` floating labels (`float_field`
      helper).
- [x] **Floating labels everywhere else** — `devise/sessions|registrations`,
      `settings/profile`, `finances/_setup`, `friendships/index` (via the new
      `float_box` helper for non-FormBuilder inputs), `vacations/_dates_panel`,
      `_vision_panel`, and the **New thread** dialog.
- Deliberate exceptions (kept on `app-field`, they aren't labelled form fields):
  the **chat composer** (placeholder + mention picker), **cost-line rows** and the
  **pledge calculator** (dense repeating/compact control rows), the **member search
  box** + inline role select, checkboxes, and **`vacation_settings/edit`** — a
  settings-row pattern (bold title + description + control) where a floating label
  would duplicate the heading.
- Deferred by design (stay full pages): **vacation_settings**, **auth**,
  **new vacation** (it redirects to the created trip).

### 2. Cross-theme sweep + retire legacy colours — DONE
- [x] **`--success` / `--warning` tokens** added to all 8 theme blocks (incl. the
      signed-out `prefers-color-scheme` fallback), plus `.text-app-success`,
      `.text-app-warning` and `.badge-danger` utilities.
- [x] **Every hardcoded colour retired from the views** — warning glyph,
      under-budget/funded/over-budget bars, preplan readiness ticks, the stay
      photo-remove badge.
- [x] **Map kind colours centralised** as `--kind-place`/`--kind-activity`/
      `--kind-stay` (sanctioned theme-neutral; kept in sync with `MapsHelper`),
      used by the legend and the event-detail watermark.
- [x] **New `sunset` theme** — coral `#F1866A` accent on a dark dusk sky.
- [x] Swept all themes on the trip page.

### 3. Screens still on the old language — DONE except the landing page
Every page now uses the display face for headings and `.app-card` surfaces; the
only non-display heading left in the app is on the parked landing page.
- [x] ~~**Dashboard**~~ — DONE: Sora heading, immersive trip cards (`.trip-card`,
  `.trip-card-scrim`, status pill, dates, avatar stack via `.avatar-ring`), 3-up
  grid, and a proper empty state. `Vacation#participant_list` + index preloads keep
  the avatars N+1-free.
- [x] ~~**Friends**~~ — DONE: Sora heading, card sections, prominent friend code,
  richer rows (avatar + code + icon-only actions on mobile), request counts and
  empty states.
- [x] ~~**DM inbox** + **chat bubbles**~~ — DONE: real bubbles (`.bubble`,
  `.msg.is-own` applied client-side via the `own-message` controller + a
  `current-user-id` meta tag, since broadcasts render identical HTML for
  everyone), centred `.system-line` pills, and a restyled inbox with avatars,
  previews and an empty state.
- [x] ~~**Profiles**~~ — DONE: accent `.profile-cover` with an overlapping avatar,
  Sora name, vibe tags as accent chips, `.stat-tile` figures and status badges on
  shared trips.
- **Landing page** — `pages/home` (parked for the future; the auth forms
  themselves already have floating labels and `.app-card`).
- [x] ~~**Settings**~~ — DONE: Sora page headers with subtitles, `.app-card`
  sections, display-size friend code, sticky settings nav; trip settings likewise.
- [x] ~~**Trip sub-panels**~~ — DONE: dates/vision/lifecycle/preplan card and the
  Finances panel now use `.app-card` + display headings. Swept **every** remaining
  `app-surface rounded-2xl border` in the app to `.app-card` (also picked up
  notifications, stay/event detail pages and the auth cards).

## Deferred / optional (nice-to-have)
- Hero **scroll-collapse** (shrink the hero into a compact bar as you scroll).
- Nested activity-card gradient inside a place segment.
- A "Not scheduled / ideas" bucket for loose activities (currently inline).
- Literal brand logos for the directions chips (would need brand colours — an explicit
  exception to the no-hex rule).
