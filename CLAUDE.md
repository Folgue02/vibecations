# Vibecations — agent instructions

A group vacation-planning app: friends form trips and plan the itinerary, stays,
travel and budget together. **Rails 8.1 · MariaDB · Devise · Hotwire (Turbo +
Stimulus) · Tailwind v4 standalone · importmap · Minitest.** No JS framework, no
image processor.

## Read these before working

| Doc | When |
|---|---|
| [docs/DOMAIN.md](docs/DOMAIN.md) | **Always.** What the app does, by module — the living spec. |
| [docs/CODE_MAP.md](docs/CODE_MAP.md) | Any server-side change. Where things live, services vs concerns, the permission vocabulary. |
| [docs/DESIGN_SYSTEM.md](docs/DESIGN_SYSTEM.md) | Any view or CSS change. Vision, tokens, component classes. |
| [docs/UI_PATTERNS.md](docs/UI_PATTERNS.md) | Any Turbo/Stimulus/CSS work. Patterns **and the gotcha list**. |
| [docs/VACATION_LIFECYCLE.md](docs/VACATION_LIFECYCLE.md) | Anything touching trip phases. |
| [docs/PRACTICES.md](docs/PRACTICES.md) · [docs/SETUP.md](docs/SETUP.md) | Conventions; getting it running. |
| [docs/TRIP_HOME_PLAN.md](docs/TRIP_HOME_PLAN.md) | **While it's live.** The staged plan for the trip Home page — settled decisions, what's deliberately out. |
| [docs/history/](docs/history) | Finished plans + the founding spec. History, **not** current truth. |

## Working with agents

This project uses the **three-role-workflow** skill: the session you're in is the
**planner**, and it delegates to a fresh `worker` (implements) and `verifier`
(attacks the result with no edit tools). Role briefs live in
[.claude/agents/](.claude/agents); the loop, handoff formats and triage rules are
in the skill. Invoke it with `/three-role-workflow`, or work directly when the
task is small — the skill's triage table says which.

## Non-negotiables

1. **Never create git commits.** The maintainer commits by hand. Leave changes in
   the working tree; at most, remind them. This holds even when a task seems to
   imply committing.
2. **Leave the docs true.** They're the only context the next agent gets — see
   *Maintaining the docs* below. At minimum, update `docs/DOMAIN.md` in the *same*
   change as any behaviour change.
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
page.driver.browser.manage.window.resize_to(1250, 950)
visit vacation_path(vacations(:beach))
sleep 0.4
page.save_screenshot("tmp/shot.png")
```
For **mobile**, `resize_to` silently bottoms out at ~500px wide in headless
Chrome — asking for 390 gives you 500. Below `sm` (640) so breakpoint logic is
still exercised, but real narrow-width crowding is not. For a true phone width:
```ruby
page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride",
  width: 390, height: 850, deviceScaleFactor: 2, mobile: true)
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

## Maintaining the docs

Treat documentation as part of the change, not an afterthought. A future agent
(or you, next session) has **only** these files — a stale doc is worse than a
missing one, because it's followed confidently.

**Update, in the same change:**

- **[docs/DOMAIN.md](docs/DOMAIN.md)** — whenever behaviour changes. Write what
  the app does *now*: edit the wrong sentence, never append "changed X to Y", and
  never add dated entries. Skip it only for pure presentation (colour, spacing,
  icons) which changes nothing about what the app *does*.
- **[docs/DESIGN_SYSTEM.md](docs/DESIGN_SYSTEM.md)** — when you add a component
  class, token or theme, or make a deliberate exception someone might later
  "fix". Undocumented exceptions get reverted by the next agent.
- **[docs/UI_PATTERNS.md](docs/UI_PATTERNS.md)** — when you introduce a front-end
  pattern, **and whenever you lose time to a trap**. If a bug took you more than a
  few minutes to understand, add it to *Gotchas* with the symptom and the fix.
  That section is the highest-value part of these docs.
- **[docs/CODE_MAP.md](docs/CODE_MAP.md)** — when you add a service, concern or
  helper, or change a convention.

**Prune as you go:**

- **Delete stale files.** A plan that has shipped is not documentation. Move it to
  [docs/history/](docs/history) with a banner saying it's history, or delete it —
  don't leave finished tracking docs where they read as current.
- **Don't start a new doc for every task.** Working notes belong in the
  conversation. Only write a file if it will still be useful in a month, and put
  it in `docs/` — **never leave loose `.md` files in the repo root** (only
  `README.md` and `CLAUDE.md` live there).
- **Fix what you notice.** If you read a doc statement that's now false, correct
  it even if it's unrelated to your task.
- **Verify claims before writing them.** Grep for the helper, class or method you
  are about to document — don't describe from memory. Check links resolve.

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

**Ask for a design pass before substantial UI work** — a new component, or a
layout whose hierarchy isn't settled. Don't iterate on taste one detail at a time;
that costs several rounds to reach what a design settles at once. Offer it, and
write the prompt: state the behavioural constraints a designer can't infer (what
may not open an overlay, what collapses, which states must look right when data is
sparse), and attach screenshots of the current state *and* the surrounding page.
Tweaks and mechanical work don't need this.

Read it with the **DesignSync MCP** — `list_files`, then `get_file` on the named
file(s); authenticate via `/design-login` if prompted. Implement the design's
**layout and structure**, but translate its palette to our theme tokens — those
mockups are single-theme (usually dark) and their hexes break every other theme.
A `support.js` in such a project is the design tool's preview runtime — ignore it.
