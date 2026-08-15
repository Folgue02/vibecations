# Vacation Planner

> **History.** The original founding spec, kept for context. Superseded by
> [`../DOMAIN.md`](../DOMAIN.md) — prefer that where the two disagree.

## Vision
A platform where users create groups for vacations and plan their ideas together: places to visit, activities, and expenses, organized into separate trips with defined members.

## Core Features (Phase 1)
- Users can send, accept, or reject friend requests
- Users can create vacations and add their friends as members
- Members can add events to a vacation: activities or places to visit, each with an expected price

## Tech Stack
- Rails (latest stable)
- MariaDB
- Hotwire (Turbo + Stimulus, Rails defaults) + Tailwind CSS, no JS framework
- Devise for authentication

## Data Models (Rough)

```
User
  - email, password (Devise)

Friendship
  - user (belongs_to User)
  - friend (belongs_to User)
  - status: pending | accepted | rejected

Vacation
  - name
  - description
  - start_date
  - end_date (optional)
  - banner_photo (Active Storage)
  - author (belongs_to User)
  - members (has_many Users, through a join table)

Event
  - vacation (belongs_to Vacation)
  - kind: activity | place
  - date / datetime
  - expected_price
```

Relationships:
```
User --has many (as requester/receiver)--> Friendship
User --has many--> Vacation (as author)
User --has many, through membership--> Vacation (as member)
Vacation --has many--> Event
```

## Non-Goals (Phase 1)
- Mobile app (web only, for now)
- Real-time chat or notifications
- Payments or expense splitting logic (expected_price is informational only)
- Multi-tenant / organizations support

## Success Metrics
- A user can send a friend request
- A user can accept or reject a friend request
- A user can see a listing of their friends
- A user can create a vacation with name, description, and banner photo
- A user can register an event (activity or place) on a vacation
