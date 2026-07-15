# Setup

## Requirements
- Ruby (see `.ruby-version` once the app is generated)
- Rails (latest stable)
- Docker + Docker Compose (for MariaDB only, Rails runs locally)

No image processor (libvips/ImageMagick) is required: vacation banner photos are
served at their original size and sized down with CSS, so uploads work out of the
box. If you later want resized/optimized variants, install libvips (`brew install
vips`) and use `.variant(...)` in the banner views.

## First Time Setup
```bash
git clone <repo>
cd vacation-planner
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
rails db:create
rails db:migrate
rails db:seed
```

## Running Tests
```bash
bin/rails test
```

## Common Issues

**Can't connect to MariaDB**
Check the container is running: `docker compose ps`

**Port 3306 already in use**
Another MariaDB or MySQL instance is likely running locally. Stop it or change the port mapping in `docker-compose.yml`.

**Port 3000 already in use**
```bash
lsof -ti:3000 | xargs kill -9
```
