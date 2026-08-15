# Vibecations — project instructions

## Keep DOMAIN.md in sync (important)

[`DOMAIN.md`](DOMAIN.md) is the living specification of what the app *should*
do, organised by module. **Whenever you add a feature or change how something
behaves, update the relevant module section in `DOMAIN.md` in the same change.**

- It describes intended behaviour, **not** a changelog — write what the app does
  now, don't append "changed X to Y" notes or dated entries.
- Put each change under the right module heading; add a new module section only
  when genuinely new surface area appears.
- If a change makes an existing statement wrong, edit that statement rather than
  adding a contradicting one.
- Deep, self-contained specs may live in their own file (as the lifecycle does
  in `VACATION_LIFECYCLE.md`); when you do that, link it from `DOMAIN.md` and
  keep the summary there accurate.

`PROJECT.md` is the original founding spec and is kept only as history — do not
treat it as current, and prefer `DOMAIN.md` when the two disagree.

## Working conventions

- Run the app with **`bin/dev`** (Procfile.dev: Rails server + `tailwindcss:watch`),
  not a bare `bin/rails server`. The watcher rebuilds CSS on save, so new Tailwind
  classes appear automatically. If you must run the server without the watcher,
  run `bin/rails tailwindcss:build` after introducing classes not already used.
- **Never create git commits.** The maintainer commits by hand. Leave changes in
  the working tree; at most, remind them to commit. This holds even if a task
  seems to imply committing — do not run `git commit` (or `git flow` finish/
  release steps that commit) unless explicitly told to in that message.
- After any change with runtime surface, verify it: run `bin/rails test`,
  `bin/rails test:system`, and `bundle exec rubocop`, and make sure all are green
  before considering it done.
- **System tests** (`test/system/`, headless Chrome via Capybara/Selenium) cover
  JS-driven behaviour — Turbo Stream updates, Stimulus controllers (tabs, modals,
  the account menu). Add one when a change relies on behaviour a request test
  can't observe. Sign in with `sign_in_as(user)` (Warden), not Devise's `sign_in`.
- After a **migration**, the running dev server holds a stale schema cache and
  will error on new columns/tables until restarted — hot-restart Puma
  (`kill -USR2 <pid>`) rather than assuming a code bug.
- Stack: Rails 8.1, MariaDB, Devise, Hotwire (Turbo + Stimulus), Tailwind v4,
  importmap. No front-end framework, no image processor (assets served at
  original size).

## UI & design conventions

- **Theme tokens are the styling contract — never hardcode colours.** The app
  ships several themes selected by `[data-theme]` on `<html>` (light, dark,
  sakura, tropical, deep sea, …), each a set of CSS custom properties defined in
  `app/assets/tailwind/application.css`. Views style themselves through the
  **semantic component classes** (`app-surface`, `app-field`, `app-modal`, `btn`
  + `btn-primary`/`btn-ghost`/`btn-muted`/`btn-danger`/`btn-warning`,
  `link-accent`/`link-nav`/`link-danger`, `banner-gradient`, `suggestion-chip`,
  `nav-count`, `text-app-muted`/`text-app-success`/`text-app-warning`,
  `tab`/`tab-active`, `app-card`, `float-field`/`float-label`/`float-input`,
  `app-check`, `bubble`, `trip-card`) and the **tokens**
  (`var(--accent)`, `var(--surface-border)`, `var(--text)`, `var(--muted)`,
  `var(--danger)`, `var(--bg-base)`, …). Do **not** put raw hex colours in markup
  — if you need a colour, use a token or add a component class in the CSS. A
  hardcoded colour looks right in one theme and wrong in the others.
- Icons are inline 20×20 SVG via the **`icon(name)` helper** (add new ones to the
  `ICONS` map in `ApplicationHelper`, not as `<svg>` in a view). Modals use the
  **`dialog` Stimulus controller** + `.app-modal`. The main layout centres content
  at `max-w-5xl`.
- **Importing a design from Claude Design** (`claude.ai/design`): read it with the
  **`DesignSync` MCP** — `list_files` to see the project, then `get_file` on the
  named file(s); the task provides the project URL/file. Authenticate via
  `/design-login` if prompted. **Implement the design's *layout and structure*,
  but translate its palette to the app's theme tokens — never copy the mockup's
  raw hex colours.** Those mockups are single-theme (usually dark); hardcoding
  their colours breaks every other theme. A `support.js` file in such projects is
  just the design tool's React *preview runtime* — ignore it, don't port it.
