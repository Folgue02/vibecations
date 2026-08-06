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
