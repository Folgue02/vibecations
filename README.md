# Vibecations

A platform where friends form groups and plan vacations together — the places
they'll visit and activities they'll do (each with an expected price), organised
into trips with defined members, guides, and tourists.

![A trip's home page: hero with dates and countdown, what needs attention, and the member roster](docs/screenshots/trip-home.png)

## What it does

**Plan the itinerary together.** Places hold the activities you'll do there, day
by day. A coverage strip shows at a glance which nights have a bed and which days
are still empty. Members suggest things, the organisers approve them, and
everyone reacts.

![Itinerary with the coverage strip and nested places/activities](docs/screenshots/itinerary.png)

**See it on a map.** Every place, activity, stay and arrival is pinned. Scrub
through the trip day by day.

![Trip map with clustered pins and a day picker](docs/screenshots/map.png)

**Keep the money honest.** Planned costs roll up against a budget target. Members
pledge toward a shared pot, and the app says how far short you are.

![Finances: planned cost against target, general costs, pledges](docs/screenshots/finances.png)

**Know who lands when.** Everyone shares their arrival and departure, so the
group knows who to expect and when.

![Arrivals and departures for each member](docs/screenshots/travel.png)

**Talk it through.** Each trip has a live group chat and topic threads, plus
direct messages between friends. A trip page updates itself while you're looking
at it.

![Trip group chat](docs/screenshots/chat.png)

**Every trip goes through a lifecycle:** Idea → Planning → On course → Finished.

![The trips list](docs/screenshots/trips.png)

### Built for phones, in eight themes

<table>
  <tr>
    <td><img src="docs/screenshots/mobile-home.png" alt="Trip home on a phone, Sakura theme" width="260"></td>
    <td><img src="docs/screenshots/mobile-itinerary.png" alt="Itinerary on a phone, Deep Sea theme" width="260"></td>
    <td><img src="docs/screenshots/mobile-chat.png" alt="Group chat on a phone, Sunset theme" width="260"></td>
  </tr>
</table>

![The itinerary in the dark theme](docs/screenshots/itinerary-dark.png)

## Tech stack

- **Rails 8.1** on **Ruby 3.4** (see `.ruby-version`)
- **MariaDB** — runs in Docker; Rails runs on the host
- **Devise** for authentication
- **Hotwire** (Turbo + Stimulus) + **Tailwind CSS v4**, importmap — no JS framework
- **Active Storage** for photos (served at original size, no image processor)
- **Minitest** for tests

## Getting started

Prerequisites: **Ruby 3.4.10** (`.ruby-version`) and **Docker** (for the database).

```bash
bundle install
cp env.example .env          # DB creds + dev secrets; the defaults work as-is
docker compose up -d         # start MariaDB
bin/rails db:prepare         # create + migrate the databases
bin/rails db:seed            # optional: a demo trip and friends
bin/dev                      # Rails server + Tailwind watcher (Procfile.dev)
```

The app runs at **http://localhost:3000**. With the seed data, sign in as
**alice@example.com** / **password123**.

> Run the app with **`bin/dev`**, not a bare `bin/rails server` — `bin/dev` also
> starts the Tailwind watcher, so new CSS classes compile as you save.

**Port 3306 already in use?** A local (Homebrew) MariaDB clashes with the Docker
one — stop it, or remap `DB_PORT` in `.env`. See [docs/SETUP.md](docs/SETUP.md) for database
management and troubleshooting.

## Everyday commands

```bash
bin/rails test           # unit + integration tests
bin/rails test:system    # system tests (headless Chrome via Capybara/Selenium)
bundle exec rubocop      # lint
bin/brakeman             # security scan

# Regenerate the README screenshots (builds its own demo trip; real map tiles)
SCREENSHOTS=1 MAP_TILES=live bin/rails test test/system/readme_screenshots_test.rb
```

## Documentation

Everything lives in [`docs/`](docs); [`CLAUDE.md`](CLAUDE.md) is the entry point
for AI agents (conventions, verification workflow, doc index).

- **[docs/DOMAIN.md](docs/DOMAIN.md)** — the living spec: what each module of the
  app does now. **Start here** to understand the product.
- **[docs/DESIGN_SYSTEM.md](docs/DESIGN_SYSTEM.md)** — the design vision, theme
  tokens and component classes. Read before touching a view.
- **[docs/UI_PATTERNS.md](docs/UI_PATTERNS.md)** — how the front end is wired
  (Turbo modals, form helpers, chat) and the gotchas that already bit us.
- **[docs/CODE_MAP.md](docs/CODE_MAP.md)** — where server-side code lives:
  services vs concerns, the permission vocabulary, the model graph's odd corners.
- **[docs/VACATION_LIFECYCLE.md](docs/VACATION_LIFECYCLE.md)** — the trip
  lifecycle (Preplan → Planning → On course → Finished) in depth.
- **[docs/PRACTICES.md](docs/PRACTICES.md)** — development conventions.
- **[docs/SETUP.md](docs/SETUP.md)** — environment setup, database management,
  troubleshooting.
- **[docs/history/](docs/history)** — finished plans and the founding spec, kept
  for context. **Not current truth** — prefer `docs/DOMAIN.md`.

## License

Copyright © 2026 folgue02. **All rights reserved.** The code is public so it can
be read and evaluated; it may not be copied, modified, or redistributed. See
[LICENSE](LICENSE).
