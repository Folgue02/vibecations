# Vibecations — Chat

Plan for the chat feature: real-time messaging inside a vacation (a **General**
channel plus topic **threads**), and — later — private **direct messages**
between friends. This is a phase plan; when a phase lands, fold its behaviour
into `DOMAIN.md` (chat has no `DOMAIN.md` section until Phase 1 ships).

> **Status.** V1 (General channel, threads, @mentions + notifications) and
> **direct messages** are built. Still deferred:
> - **`#event` / `$stay` references** — these really need the inline picker, which
>   is also deferred, so mentions stay `@user` typed by name.
> - Editing/deleting messages, moderation, unread indicators (see *Future*).

---

## Data model (unified)

- **Conversation** — `kind` enum `{ direct, general, thread }`.
  - `vacation_id` — null for `direct`; set for `general` / `thread`.
  - `title` — threads only (General uses a fixed label).
  - `created_by_id` — the thread's creator (shown in the channel list).
  - Invariants: exactly one `general` per vacation; one `direct` per unordered
    user-pair.
- **ConversationParticipant** (join) — used for **direct** conversations only
  (the two users). **Channels derive membership from the vacation's current
  participants** — so removed members lose access automatically and new members
  get full history automatically, with no rows to sync. (Also the future home
  for per-user "last read" pointers.)
- **Message** — `conversation_id`, `user_id` (author), `body` (raw text with
  mention markers), timestamps. **V1: create + read only** — no edit, no delete.
- **MessageReference** (join, polymorphic) — `message_id`, `referenceable_type`,
  `referenceable_id`, stored as **plain columns with no cascading FK** so a
  deleted target renders as a broken reference instead of taking the message
  with it. V1 writes only `User` rows; `Event`/`Stay` slot in later with no
  migration.
- **Notification** — `recipient_id`, `kind` (`mention`), `message_id`, `read_at`.
  Surfaces mentions in the existing notification centre.

---

## Cross-cutting rules

- **Authorization (hard requirement).** A conversation loads only for a member
  (channel: a current vacation participant). The page renders
  `turbo_stream_from @conversation` only after that check, and the **signed
  stream name** stops anyone forging a subscription to another conversation. On
  posting, the server **re-validates every mention** is in scope (an `@user`
  must be a member of the conversation).
- **Real-time.** New messages broadcast a Turbo Stream append to the
  conversation's stream (Solid Cable in prod, async in dev, test adapter in
  test — no Redis). **The server is the source of truth; no optimistic UI.**
  - *Accepted V1 limitation:* a member removed mid-session keeps receiving on an
    already-open socket until they navigate/reload (a live subscription can't be
    revoked). Access is re-checked every request, so it self-heals on navigation.
- **Locking.**
  - `general` → **always open**, even after the trip is finished.
  - `thread` → **read-only once the trip is finished**.
  - Locked = no posting; history stays visible.
- **`@user` mentions (V1).** Typed by name — **no inline autocomplete**. On post,
  each `@` is matched (longest-match) against the conversation's participant
  names; a match becomes a mention chip (a styled name now, a profile link once
  profiles exist) and a notification; unmatched `@text` stays plain text.

---

## V1

### Phase 1 — General channel + foundation
- Conversation / Message models; a `general` conversation auto-created with each
  vacation (backfill existing vacations).
- A **"Chat" tab** on the vacation page listing its conversations — **General
  pinned on top**, threads below showing their author.
- Post and read plain-text messages; **real-time** delivery; **participant-only**
  authorization (controller check + signed stream).
- All accepted participants can post; General is always open.
- Tests: model, request/authorization, and a system test for posting + live render.

### Phase 2 — Threads
- Any participant can **create** a thread (title + creator).
- Channel list/switcher in the Chat tab; threads are **read-only once finished**.
- (Thread deletion is deferred — see *Future*.)
- Tests: creation, per-state locking, listing.

### Phase 3 — `@user` mentions + notifications
- Parse `@name` on post → mention chip + `MessageReference` (User) + server-side
  validation that the user is a participant.
- Each mention creates a **Notification**, shown as a new **"Mentions" category**
  in the notification centre, and counted by the navbar bell.
- Tests: parsing/longest-match, validation, chip render, notification creation.

---

## Done since V1

- **Direct messages** — private 1:1 on the `/conversations` (Messages) page.
  Startable when the two users are **friends OR share an accepted vacation**;
  `Conversation#dm_open?` recomputed on access, so a DM **locks when neither
  friendship nor a shared trip holds**. `@user` mentions only. Reuses the
  message model, rendering, real-time, pagination, and mention pipeline.

## Future (specified, deferred)

- **`#event` / `$stay` references + inline picker** — `#`=event, `$`=stay, only
  in vacation channels. A while-typing picker (plain `<textarea>`, candidate
  lists embedded in the page — no `contenteditable`, no autocomplete API; tokens
  become markers on submit). Chips deep-link to the vacation tab and scroll to
  the item; a missing/out-of-scope target renders as a **broken reference**.
- **Editing & deleting messages** — edit own, delete own.
- **Moderation** — the vacation **author** deletes others' messages; **guides**
  delete threads.

Built after V1: **unread indicators** — a unified `conversation_reads` pointer
(read-on-open plus a debounced live read-ping while you're viewing at the
bottom), with unread badges in the Chat tab and DM inbox. Not yet: a navbar
total, or baselining a new member's backlog to when they joined.

### Out of scope (not planned)
Presence / online status, typing indicators, read receipts, message reactions,
image/file uploads, in-chat search, threads-within-threads, group DMs.

---

## Guardrails — where this could spiral

1. **Inline mention/reference editor** — the top risk, and the reason `#`/`$`
   references and even `@` autocomplete are out of V1. When built: plain
   `<textarea>`, embedded candidate lists (no API), tokens→markers on submit,
   trigger only at word boundaries.
2. **Notifications turning into a framework** — keep the `Notification` model to
   mentions only, reusing the existing bell/centre. Unread message counts stay
   deferred.
3. **Real-time edge cases** — server is source of truth, no optimistic UI; the
   removed-member live-socket case is an accepted limitation.
4. **DM "open" predicate** — one computed `dm_open?`, recomputed on access; no
   event-sourced lock/unlock transitions.
5. **Moderation / soft-delete / edit history** — all out of V1; V1 messages are
   post-and-read only.
6. **Message formatting** — plain text + mention chips only; no markdown.
