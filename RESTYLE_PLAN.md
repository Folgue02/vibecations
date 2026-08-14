# Restyle plan — "bold & immersive"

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

### 1. Forms — highest impact (IN PROGRESS)
**Decided:** true **Turbo-Frame modals** on desktop / **bottom-sheets** on mobile,
loaded over the page you came from, with **floating-label** fields.

Infrastructure (DONE): `shared/_modal` wrapper + `#modal` turbo-frame in the layout
+ `modal` Stimulus controller (auto-open, animate, clear-on-close) + `.form-modal`
CSS (desktop dialog / mobile sheet) + morph meta. Controllers use
`ApplicationController#respond_saved` (frame → close modal + `turbo_stream.refresh`;
else redirect) and `turbo_frame_request?` so new/edit render a **modal on click-
through** but a **full page on direct navigation** (keeps request specs green).

- [x] **Events** — new/edit open as modal/sheet; triggers (`Add place/activity`, card
      `Edit`, segment add) target the frame; amber notice box de-hardcoded.
- [x] **Stays** — new/edit open as modal/sheet (Add stay, card `Edit`, detail-page
      `Edit`); photo-crop flow still works (direct-nav edit stays a full page).
- [x] **Edit vacation** — hero `Edit` opens the vacation form as a modal/sheet.
- [x] **Travel plans** — the inline card became a **ticket + Add/Edit-your-travel
      button** that opens a modal (new `new` action/route; upsert = add/edit in one).
- [x] **Floating-label fields** — all four form partials (`events`, `stays`,
      `vacations`, `travel_plans`) now use `.float-field` via a `float_field`
      helper; selects/dates/textarea handled in CSS. Emoji picker + cost-line rows
      keep their own widget styling. (Auth/settings forms still to get the same.)
- Deferred by design: **vacation_settings** (big settings page) and **auth**
  (sign-in/up are standalone pages) stay full pages — they get floating labels but
  not modals. **New vacation** stays a page too (it redirects to the new trip).

### 2. Cross-theme sweep + retire legacy colours
Verify every surface in **light, dark, sakura, dark_sakura, tropical, deep_sea**, and
convert the remaining hardcoded colours to new **`--warning`** / **`--success`** tokens:
- `#b45309` warning glyph — `vacations/show.html.erb:115`
- `#10b981` under-budget — `vacations/show.html.erb:285`, `finances/_pledges.html.erb:30`
- `#f59e0b` over-budget bar — `finances/_dashboard.html.erb:74`
- `text-emerald-600` / literal Tailwind colour utilities — `vacations/show.html.erb`
  (preplan readiness), `stays/_form.html.erb`, `events/show.html.erb`
- Add `--warning` / `--success` (+ hover/on- variants) to every `[data-theme]` block.

### 3. Other screens (not yet touched)
Bring these up to the new language (cards, type, tokens, top bar):
- **Dashboard** — `vacations/index` (+ `_vacation` card), `new`/`edit`.
- **Chat** — `messages/_message`, index/create turbo streams.
- **Profiles** — `profiles/*`.
- **Auth** — `devise/sessions/new`, registrations, passwords.
- **Finances / Travel** panels — align cards, chips, progress bars to the new styles.
- **Trip sub-panels** — `_dates_panel`, `_vision_panel`, `_lifecycle`, preplan readiness
  card (still `rounded-2xl border app-surface` + emerald text).

## Deferred / optional (nice-to-have)
- Hero **scroll-collapse** (shrink the hero into a compact bar as you scroll).
- Nested activity-card gradient inside a place segment.
- A "Not scheduled / ideas" bucket for loose activities (currently inline).
- Literal brand logos for the directions chips (would need brand colours — an explicit
  exception to the no-hex rule).
