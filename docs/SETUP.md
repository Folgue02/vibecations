# Setup

## Requirements
- Ruby 3.4 (see `.ruby-version`)
- Rails 8.1 — installed by `bundle install`, not a system prerequisite
- Docker + Docker Compose (for MariaDB only; Rails runs locally)

No image processor (libvips/ImageMagick) is required: vacation banner photos are
served at their original size and sized down with CSS, so uploads work out of the
box. If you later want resized/optimized variants, install libvips (`brew install
vips`) and use `.variant(...)` in the banner views.

## First Time Setup
```bash
git clone <repo>
cd vibecations
bundle install
cp env.example .env
docker compose up -d
bin/rails db:create
bin/rails db:migrate
bin/rails db:seed
bin/dev
```

## Database
MariaDB runs in Docker. Rails connects to it over `localhost:3306`.

Start the database:
```bash
docker compose up -d
```

Stop the database:
```bash
docker compose down
```

Reset the database (drops volume, loses data):
```bash
docker compose down -v
docker compose up -d
bin/rails db:create
bin/rails db:migrate
bin/rails db:seed
```

## Running Tests
```bash
bin/rails test
```

## Production storage (Railway)

Active Storage uploads (vacation banners, avatars, stay photos) are written to
local disk at `/rails/storage`. Railway containers have an **ephemeral
filesystem**, so a **persistent volume** must be mounted there or uploads vanish
on every deploy:

1. On the **app** service, add a **Volume** with mount path **`/rails/storage`**.
2. Redeploy.

The container starts as root, `chown`s the (root-owned) freshly-mounted volume to
the app user, then drops to it via `gosu` (see `bin/docker-entrypoint`), so the
app can write to the volume while still running unprivileged. Files uploaded
after the volume is attached persist across deploys. (Note: this ties storage to
a single app instance — a Railway volume can't be shared across replicas.)

## Live updates in production

A trip page updates itself while several people plan (see DOMAIN). Two things
have to be true for a broadcast to reach anyone:

- **A job worker must be running.** The broadcast is enqueued, and production
  uses Solid Queue — with no worker the job sits in the queue and nobody's page
  ever updates. Set **`SOLID_QUEUE_IN_PUMA=true`** (or run a worker service).
  Push notifications have the same dependency.
- **Solid Cable's database lives in `storage/`**, which is the persistent volume
  mounted at `/rails/storage` (above). Nothing extra to do — but if that volume
  is ever missing, broadcasts go with it.

If updates stop arriving, check those two before anything in the browser.

## Common Issues

**Can't connect to MariaDB**
Check the container is running: `docker compose ps`

**Port 3306 already in use**
Another MariaDB or MySQL instance is likely running locally. Stop it or change the port mapping in `docker-compose.yml`.

**Port 3000 already in use**
```bash
lsof -ti:3000 | xargs kill -9
```
