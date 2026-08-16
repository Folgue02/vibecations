# Design system

How Vibecations looks and why. Read this before touching any view or stylesheet.
The behaviour spec lives in [DOMAIN.md](DOMAIN.md); the implementation patterns
in [UI_PATTERNS.md](UI_PATTERNS.md).

## The vision

**Bold, immersive, travel-magazine** (Airbnb-ish), **phone-first**. The app is a
quiet guide: *"you gather, I guide"*. Content is the hero — chrome recedes.

Decisions already made. Don't relitigate them without a reason:

- **Type** — self-hosted **Sora** (display) + **Plus Jakarta Sans** (body), in
  `public/fonts/`, exposed as `--font-display` / `--font-body`. Headings use
  `.font-display`; body text inherits.
- **Nav** — desktop **top bar** (global) + **left section sidebar** (per-trip) +
  **right members rail**; mobile a **contextual bottom bar**
  (Events · Stays · Travel · Chat · More).
- **Trip page** — a full-bleed **hero** with the photo bleeding to the edges and
  dissolving into the page; sections are a sidebar, not tabs.
- **Imagery** is reserved for the **hero**, **stays** and **dashboard cards**.
  Everywhere else is type + tokens.
- **Forms** are **floating-label** fields inside **modals / bottom-sheets**.
- **Map** is a List/Map toggle inside Events, not its own section.

## The styling contract

**Never hardcode a colour.** Every theme (`light`, `dark`, `sakura`,
`dark_sakura`, `tropical`, `deep_sea`, `sunset`) defines the same token set in
`app/assets/tailwind/application.css`, selected by `[data-theme]` on `<html>`:

```
--bg-base --app-bg --text --muted --surface --surface-border
--field --field-border --accent --accent-hover --on-accent
--success --warning --danger
```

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
| `trip-hero`, `trip-hero-scrim`, `trip-hero-fallback`, `hero-chip`, `hero-btn` | the trip hero |
| `bubble`, `bubble-other`, `msg.is-own`, `system-line` | chat |
| `profile-cover`, `stat-tile`, `avatar-ring` | profiles + avatar stacks |
| `toolbar`, `toolbar-divider`, `segmented`, `section-link`, `bottom-tab` | chrome |
| `text-app-muted` / `text-app-success` / `text-app-warning` | text colour |
| `link-accent` / `link-nav` / `link-danger` | links by intent |
| `app-modal` (+ `app-modal-plain`), `form-modal` | dialogs — see [UI_PATTERNS.md](UI_PATTERNS.md) |
| `sheet-grabber`, `sheet-tile` (+ `sheet-tile-round`), `sheet-kind`, `sheet-banner` (+ `sheet-banner-danger`), `facts-card`, `facts-row`, `form-sheet-foot`, `btn-sheet` (+ `btn-sheet-form`), `chip-add`, `polarity-dot` | the event/stay detail sheet |
| `menu-panel`, `icon-btn` | dropdown surfaces and bare icon buttons |
| `act-tile`, `banner-gradient`, `mention`, `vibe-chip` | activity tiles, photo-less banners, @mentions, profile tags |

Buttons take a `btn-sm` modifier. The full set — including internal sub-parts not
listed here (`form-sheet-body`, `hero-overlay`, `trip-card-media`, …) — lives in
`app/assets/tailwind/application.css`, grouped under comment headers. **That file
is the source of truth; skim it before inventing a class.**

If you need a colour, use a token. If you need a new visual, add a component
class — don't inline hex.

### The only sanctioned exceptions

1. **Hero chrome** (`.trip-hero-scrim`, `.hero-chip`, `.hero-btn`) is
   deliberately theme-neutral: it's light text over photography, and reads the
   same in every theme.
2. **`.btn-sheet` is off the button scale, on purpose.** The detail sheet's
   footer buttons (Edit / Remove, Approve / Edit / Reject) are ~46px tall,
   `1rem`-rounded, and split the footer's width equally — bigger than `.btn` and
   far bigger than `.btn-sm`. A sheet footer is a *primary touch target*,
   especially on a phone where it sits over the home indicator. Don't "fix" it
   back to `btn-sm`. Colour still comes from the normal variants
   (`btn btn-muted btn-sheet`); a `button_to` needs `form_class:
   "button_to btn-sheet-form"`, because the `<form>` is the actual flex child.
3. **Map kind colours** — `--kind-place`, `--kind-activity`, `--kind-stay` — are
   theme-neutral because they must match the Leaflet pins. They're defined once
   in `:root` and **kept in sync with `MapsHelper`**, which needs the raw values
   server-side to build marker payloads. The detail sheet's `.sheet-tile` reuses
   them, so an item's tile, its pin and the map legend all read as one thing.

Anything else with a hex in it is a bug. To check:

```bash
grep -rn "#[0-9a-fA-F]\{6\}" app/views | grep -v "rgba\|hero\|_theme_icon"
grep -rn "text-emerald\|bg-red-[0-9]\|text-amber" app/views   # literal Tailwind colours
```

## Deliberate inconsistencies

These look like misses but are choices — leave them alone unless asked:

- The **chat composer**, **cost-line rows**, the **pledge calculator** and the
  **member search box** keep plain `app-field` styling. They're dense repeating
  or single-purpose controls, not labelled form fields; floating labels would
  make them tall and cramped.
- **`vacation_settings/edit`** uses a settings-row pattern (bold title +
  description + control). A floating label would duplicate the title.
- **Nested cards** (travel tickets, preplan proposal/vision cards) use
  `rounded-xl` rather than `.app-card`'s larger radius, so nesting reads clearly.
  `.facts-card` follows the same rule and is **border-only** — it sits inside a
  sheet that is already an opaque surface, so a second frosted layer would only
  muddy it.
- The **landing page** (`app/views/pages/home`) is intentionally *not* restyled
  yet — it's parked for a future pass.

## Adding a theme

1. Add a `[data-theme="name"]` block in `application.css` defining **every**
   token (copy an existing block; a missing token silently inherits and breaks).
2. Add the name to `User::THEMES` and `ApplicationHelper::THEME_META`.
3. Add a branch to `app/views/settings/_theme_icon.html.erb`.
4. Screenshot the trip page in it — the hero, a form modal, and a checked
   `.app-check` (dark `--on-accent` themes are where things break).
