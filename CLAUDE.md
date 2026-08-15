# Vibecations — agent instructions

A group vacation-planning app: friends form trips and plan the itinerary, stays,
travel and budget together. **Rails 8.1 · MariaDB · Devise · Hotwire (Turbo +
Stimulus) · Tailwind v4 standalone · importmap · Minitest.** No JS framework, no
image processor.

## Read these before working

| Doc | When |
|---|---|
| [docs/DOMAIN.md](docs/DOMAIN.md) | **Always.** What the app does, by module — the living spec. |
| [docs/DESIGN_SYSTEM.md](docs/DESIGN_SYSTEM.md) | Any view or CSS change. Vision, tokens, component classes. |
| [docs/UI_PATTERNS.md](docs/UI_PATTERNS.md) | Any Turbo/Stimulus/CSS work. Patterns **and the gotcha list**. |
| [docs/VACATION_LIFECYCLE.md](docs/VACATION_LIFECYCLE.md) | Anything touching trip phases. |
| [docs/PRACTICES.md](docs/PRACTICES.md) · [docs/SETUP.md](docs/SETUP.md) | Conventions; getting it running. |
| [docs/history/](docs/history) | Finished plans + the founding spec. History, **not** current truth. |

## Non-negotiables

1. **Never create git commits.** The maintainer commits by hand. Leave changes in
   the working tree; at most, remind them. This holds even when a task seems to
   imply committing.
2. **Keep `docs/DOMAIN.md` in sync** in the *same* change. It describes what the
   app does *now* — edit the wrong statement, don't append "changed X to Y".
   Skip it only for pure presentation (colours, spacing, icons).
3. **Never hardcode a colour.** Use theme tokens or add a component class —
   see [DESIGN_SYSTEM.md](docs/DESIGN_SYSTEM.md). A hex looks right in one theme
   and wrong in the other six.
4. **Don't invent a new pattern** when one exists. Forms are modals, surfaces are
   `.app-card`, icons come from the `icon()` helper's `ICONS` map.

## Running it

- **`bin/dev`** (Procfile.dev: Rails + `tailwindcss:watch`) — not a bare
  `bin/rails server`. The watcher rebuilds CSS on save. Without it, run
  `bin/rails tailwindcss:build` after adding classes.
- After a **migration** the running server holds a stale schema cache — hot-restart
  Puma (`kill -USR2 <pid>`) rather than hunting a phantom code bug.

## Verifying your work

Green tests are necessary, not sufficient — **most UI bugs are invisible to the
suite**. Every change with runtime surface:

**1. Run the tests.**
```bash
bin/rails test                              # unit + integration
bin/rails test test/system/<relevant>_test.rb
bundle exec rubocop
```
Before declaring a task done, run the **whole** system suite serially:
```bash
PARALLEL_WORKERS=1 bin/rails test:system
```
The parallel run flakes on a loaded machine (many headless browsers); serial is
deterministic. Running only a subset is how a stale assertion slips through.

**2. Look at it.** For anything visual, write a throwaway system test that
navigates, screenshots, and then **read the image**:

```ruby
# test/system/tmp_shot_test.rb — delete when done
page.driver.browser.manage.window.resize_to(1250, 950)   # and 390x850 for mobile
visit vacation_path(vacations(:beach))
sleep 0.4
page.save_screenshot("tmp/shot.png")
```
Check **mobile and desktop**, and a second theme when colour is involved. Delete
the temp test and the PNGs afterwards.

**3. Measure when "does it line up?" matters.** Don't eyeball alignment or
animation — assert it:
```ruby
page.evaluate_script("getComputedStyle(document.querySelector('.x')).opacity")
page.evaluate_script("document.querySelector('.x').getBoundingClientRect().left")
```

**4. Check the states you didn't build for** — empty lists, long names, a member
with no data, the reader's own row vs someone else's, and permission variants
(author / guide / tourist).

## Testing notes

- **System tests** (`test/system/`, headless Chrome) cover JS-driven behaviour —
  Turbo Streams, Stimulus controllers, modals. Add one when a change relies on
  behaviour a request test can't observe.
- Sign in with **`sign_in_as(user)`** (Warden), not Devise's `sign_in`.
- **Native date/time inputs ignore typed ISO values** in headless Chrome — set
  them with JS (`el.value = …` + dispatch an `input` event), as
  `date_range_bounds_test` does.
- Capybara does **not** match `aria-label` by default; target those with CSS.

## Importing a design from Claude Design

Read it with the **DesignSync MCP** — `list_files`, then `get_file` on the named
file(s); authenticate via `/design-login` if prompted. Implement the design's
**layout and structure**, but translate its palette to our theme tokens — those
mockups are single-theme (usually dark) and their hexes break every other theme.
A `support.js` in such a project is the design tool's preview runtime — ignore it.
