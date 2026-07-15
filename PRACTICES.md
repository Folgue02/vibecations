# Development Practices

## Git Workflow
- Feature branch: `feature/short-description`
- Small, frequent commits
- Commit message: clear, present tense (e.g. `Add friend request model`)
- Squash before merge if the branch history is messy

## Code Style
- Follow Rubocop defaults (`rubocop-rails`)
- Descriptive names over short ones
- Methods do one thing
- No commented-out code, delete it
- Fat models, thin controllers; extract to a service object once a controller action does more than "find, call, respond"

## Rails-Specific Conventions
- Use service objects (`app/services/`) for multi-step business logic (e.g. creating a vacation and its default membership)
- Use Pundit-style policy objects (`app/policies/`) for authorization rules once they get more complex than "is the current user the author?"
- Keep validations and scopes on the model, not scattered in controllers
- Use enums for fixed sets of values (e.g. `Friendship#status`, `Event#kind`)
- Use `belongs_to`/`has_many` with explicit `dependent:` options, don't leave orphaned records to chance
- Prefer database-level constraints (`null: false`, foreign keys, unique indexes) alongside model validations

## Testing
- Test model validations, associations, and scopes
- Test service objects thoroughly, this is where the business logic lives
- Controller tests: happy path plus the main failure cases (unauthorized, invalid params)
- Don't test framework behavior Rails already tests (e.g. that `validates :presence` works)

## Before Pushing
```bash
bundle exec rubocop -A
bundle exec rspec
```

## Code Review Checklist
- [ ] Tests pass
- [ ] No obvious bugs or unhandled edge cases
- [ ] Follows naming conventions
- [ ] No commented-out code
- [ ] Errors are handled, not swallowed silently

## Database Changes
- Migrations must be reversible: use `change` when possible, or write both `up` and `down`
- Test the rollback locally before merging: `rails db:rollback`
- Never edit a migration that has already been merged, write a new one instead

## Secrets
- Use Rails encrypted credentials (`rails credentials:edit`) for production secrets
- Local development secrets go in `.env`, which is never committed
