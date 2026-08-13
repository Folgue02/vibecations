# Vacation settings — tracking doc

> Working plan for the trip-level settings feature on this branch. **Temporary** —
> delete when it lands. Permanent spec goes in `DOMAIN.md`.

A per-vacation config window (author-only) whose toggles bend how the app's
modules behave for that trip. Stored as columns on `vacations` (matching the
existing `anonymous_pledges` style — real defaults + validation).

## The settings (v1)

| Setting | Column | Type | Default |
|---|---|---|---|
| Lock finances once the trip starts | `lock_finances_when_started` | bool | **true** |
| Lock itinerary once the trip starts | `lock_itinerary_when_started` | bool | **false** |
| Allow suggestions (tourists can propose) | `allow_suggestions` | bool | **true** |
| Reactions enabled | `reactions_enabled` | bool | **true** |
| Anonymous pledges (relocated from finances setup) | `anonymous_pledges` | bool | false |
| Who can invite | `invite_policy` | enum | **guides** (author + guides) |
| Guides can drive lifecycle | `guides_manage_lifecycle` | bool | **true** |
| Guides can appoint guides | `guides_appoint_guides` | bool | **false** |

`invite_policy` enum (prefix `invite`): `author_only` · `guides` · `everyone`.

Settings are **author-only** (`can_administer?`), edited on a dedicated page
reached by a gear in the trip header.

## How each toggle hooks in

Most gating already flows through a few predicates, so wiring is concentrated in
the `Vacation` model:

- **Lock finances/itinerary** → new `finances_editable?` / `itinerary_editable?`
  (false when finished, or when on-course + the matching lock). `manages_events?`,
  `can_add_content?`, `manages_finances?`, and pledging read these instead of raw
  `editable?`.
- **Allow suggestions** → `can_add_content?` lets a non-manager add only when
  `allow_suggestions?`.
- **Reactions enabled** → `Event#reactable?` / `Stay#reactable?` return false when off.
- **Who can invite** → `can_add_members?` branches on `invite_policy`.
- **Guides drive lifecycle** → `can_manage_lifecycle?(user)` gates start/finish/
  revert/reopen (begin-planning + delete stay author-only).
- **Guides appoint guides** → `can_appoint_guides?(user)` gates promote-to-guide
  and invite-as-guide.

## Slices

### Slice 1 — scaffold + behavior toggles ✅ DONE
- [x] Migration: the 7 new columns (all but `anonymous_pledges`) + `invite_policy` enum
- [x] `Vacation`: enum + `finances_editable?`/`itinerary_editable?`; rewire
      `manages_events?`, `can_add_content?`, `manages_finances?`
- [x] `VacationSettingsController` (author-only) + route + settings page + header gear
- [x] Relocate **anonymous pledges** into the settings page (removed from finances setup)
- [x] Wire: lock finances (pledging + budget), lock itinerary (add content),
      allow suggestions, reactions on/off (`reactable?` on Event & Stay)
- [x] Tests + DOMAIN.md (new "Trip settings" section)

**Verified green:** 362 unit/integration + 57 system tests, rubocop clean. Only the
five Slice-1 toggles are surfaced on the settings page; `invite_policy`,
`guides_manage_lifecycle`, `guides_appoint_guides` columns exist (with defaults)
but are wired + surfaced in Slice 2.

### Slice 2 — permission policies
- [ ] Wire `invite_policy`, `guides_manage_lifecycle`, `guides_appoint_guides`
- [ ] Surface those three controls on the settings page
- [ ] Tests + DOMAIN.md

### Phase 2 (later)
- [ ] Per-trip **currency** (default EUR) — routes all money display + the pledge JS

## Verify each slice
`bin/rails test`, `bin/rails test:system`, `bundle exec rubocop` green. Never
commit — the maintainer commits between slices.
