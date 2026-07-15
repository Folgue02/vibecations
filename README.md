# Vibecations

A platform where friends form groups and plan vacations together: the places
they'll visit and the activities they'll do, each with an expected price,
organized into separate trips with defined members.

See [PROJECT.md](PROJECT.md) for the product vision and [PRACTICES.md](PRACTICES.md)
for development conventions.

## Tech Stack
- **Rails 8.1** (Ruby 3.4)
- **MariaDB** (runs in Docker; Rails runs on the host)
- **Devise** for authentication
- **Hotwire** (Turbo + Stimulus) + **Tailwind CSS**, no JS framework
- **Active Storage** for vacation banner photos
- **Minitest** for tests

## Getting Started
Requires Ruby 3.4 (see `.ruby-version`) and Docker.

```bash
bundle install
cp env.example .env
docker compose up -d      # start MariaDB
bin/rails db:create
bin/rails db:migrate
bin/rails db:seed         # optional demo data
bin/dev                   # starts Rails + Tailwind watcher
```

The app runs at http://localhost:3000. With the seed data you can sign in as
`alice@example.com` / `password123`.

Full instructions, including database management and troubleshooting, are in
[SETUP.md](SETUP.md).

## Features (Phase 1)
- Send, accept, and reject friend requests; see your friends list
- Create vacations (name, description, dates, banner photo) and add friends as members
- Add events to a vacation — activities or places to visit — each with an
  expected price

## Running Tests
```bash
bin/rails test
```

## Code Quality
```bash
bundle exec rubocop -A    # style
bin/brakeman              # security scan
```
