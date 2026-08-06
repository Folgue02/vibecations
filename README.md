# Vibecations

A platform where friends form groups and plan vacations together — the places
they'll visit and activities they'll do (each with an expected price), organised
into trips with defined members, guides, and tourists.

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
bin/rails db:seed            # optional: demo trips, friends, and chat
bin/dev                      # Rails server + Tailwind watcher (Procfile.dev)
```

The app runs at **http://localhost:3000**. With the seed data, sign in as
**alice@example.com** / **password123**.

> Run the app with **`bin/dev`**, not a bare `bin/rails server` — `bin/dev` also
> starts the Tailwind watcher, so new CSS classes compile as you save.

**Port 3306 already in use?** A local (Homebrew) MariaDB clashes with the Docker
one — stop it, or remap `DB_PORT` in `.env`. See [SETUP.md](SETUP.md) for database
management and troubleshooting.

## Everyday commands

```bash
bin/rails test           # unit + integration tests
bin/rails test:system    # system tests (headless Chrome via Capybara/Selenium)
bundle exec rubocop      # lint
bin/brakeman             # security scan
```

## Documentation

- **[DOMAIN.md](DOMAIN.md)** — the living spec: what each module of the app does
  now, module by module. **Start here** to understand the product.
- **[PRACTICES.md](PRACTICES.md)** — development conventions and workflow.
- **[SETUP.md](SETUP.md)** — detailed environment setup, database management, and
  troubleshooting.
- **[VACATION_LIFECYCLE.md](VACATION_LIFECYCLE.md)** — the trip lifecycle
  (Planning → On course → Finished) in depth.
- **[CHAT.md](CHAT.md)** — the chat and @mentions subsystem.
- **[BACKLOG.md](BACKLOG.md)** — planned and deferred work.
- **[PROJECT.md](PROJECT.md)** — the original founding vision (kept as history;
  prefer `DOMAIN.md` where the two disagree).
