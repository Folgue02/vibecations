# Vibecations — Domain reference

What the application is meant to do, described by module. This is a **living
specification of intended behaviour**, not a changelog: when a feature is added
or its behaviour changes, update the relevant module here so this file always
describes how the app *should* work today.

Vibecations is a group vacation-planning app. People become friends, form trips
together, and collaboratively plan the itinerary (activities and places),
accommodation, and budget. A trip moves through a lifecycle from planning, to
being underway, to finished.

---

## Accounts & identity

- Authentication is handled by Devise (email + password).
- Every user has a **nickname** (optional, ≤40 chars) and a **friend code** — a
  unique 5-digit code assigned once at sign-up, used to receive friend requests
  and, because it's unique, to tell apart people who share a display name. It's
  shown muted next to names in identity/roster spots (member lists, the DM inbox
  and header) and in the mention picker.
- Users can upload a square **avatar** (cropped to 1:1 in-browser before upload —
  see *Image uploads*). Without one, they get a **generated tile**: their initials on a
  colour derived from their name (stable — the same name always maps to the same
  colour), shown consistently everywhere an avatar appears.
- **Display names:**
  - `display_name` — the nickname, falling back to the email. Shown to people
    who already share context with the user (friends, co-members).
  - `public_name` — the nickname, falling back to `User #<friend_code>`. Used
    where the user shouldn't have their email exposed (e.g. a request sent to
    someone found only by their code). The email is never shown publicly.
- Users choose a **theme** for the UI (see *Theming*).
- A user may opt out of receiving friend requests (`accepts_friend_requests`).

## Friendships

- Friendship is a **directed request** from a requester to a receiver, with a
  status of pending / accepted / rejected. Once accepted it's treated as mutual
  — a user's friend list is the accepted set from either direction.
- A request is sent by entering another user's **friend code**. Self-requests and
  duplicate requests (in either direction) are rejected with a reason.
- **Silent drop:** if the recipient has disabled incoming requests, the sender
  sees the same success message but no request is created — the opt-out is never
  revealed.
- Either party can remove a friendship; the receiver can accept or reject a
  pending request. Requests are actionable from the Friends page and the
  Notification centre.

## User profiles

- Every user has a **public profile** at `/users/<friend_code>`, reachable by
  clicking their name or avatar anywhere (member lists including pending
  invitations, the funding card's pledge rows, travel tickets, friends,
  requests, chat @mentions, reactor avatars). **Email is never shown** — the name always uses
  `public_name`.
- **Everyone sees:** avatar, name, a short **bio**, and self-declared **travel
  vibe tags** (Relaxing, Cultural, Foodie…). Bio + tags are edited in
  **Settings → Account**.
- **Friends additionally see** a *You & X* panel: **vacations together**, **days
  together** (summed durations of shared trips that are finished or on-course —
  planning trips don't count), **friends in common** (as avatars), the shared-trip
  list, and the member-since date.
- A **state-aware friend button**: your own profile → *Edit profile*; already
  friends → *Friends*; a request pending → *Request sent* / *Accept request*;
  otherwise → *Add friend* (which preserves the silent request opt-out — the
  button behaves the same whether or not they accept requests).

## Vacations

- A **vacation** (trip) is owned by its **author** and has a name, description,
  optional banner photo, a start date (required except in **preplan**), and an
  optional end date (open-ended trips are allowed). End date, if set, must be ≥
  start date.
- The trip page is a set of **section panels** (Events, Stays, Travel, Finances,
  Chat, …) plus a **Home** panel. Opening a trip lands on **Home**; a link that
  names a tab, or that opens an item, lands on that tab instead and is never
  redirected. The open panel is named by a `?tab=` parameter, which is what a
  redirect after any write carries: removing a stay comes back to Stays, a date
  vote to Dates, a pledge to Finances, and so on. Two things don't name a tab:
  changing the trip's **phase** lands on Home, where the phase controls live,
  and a **membership change returns you to the page you were on**, since the
  roster is a panel on mobile and the side rail on desktop.
- **Home carries the full-bleed hero banner** (banner photo or an accent
  gradient) holding the status/date pills, a **pace chip**, the title,
  description and member avatar-stack. Its bottom edge **dissolves into the page's
  own background colour**, not into a dark band, so the photo bleeds into the page
  rather than ending on a line; its only chrome is the top-right action
  row (warnings, and Settings/Edit for the author) — getting back to the trip
  list is the top bar's job. On desktop the description sits permanently under
  the title; on mobile it's hidden until you **tap the title**, which unfurls it
  inside the banner (scrollable) and tucks the avatars away. No other panel shows
  the hero.
  - The **pace chip** is solid rather than glassy, so the countdown is the
    loudest thing in the chip row. While planning it reads *"6 days to go"* /
    *"1 day to go"* / *"Starts today"* / *"Start date passed"*; while the trip
    runs it reads *"Day 3 of 8"* — or just *"Day 3"* on an open-ended trip, or
    one still running past its end date. Preplan has no dates to pace against
    and a finished trip has nowhere left to go, so neither states one.
  - A trip with **no banner photo** offers **"+ Add a cover photo"** as a dashed
    chip beside them — only to someone who may edit the trip, and it just opens
    the trip's ordinary edit form.
- **Home states what's going on with the trip**, in a grid of cards below the
  hero — six columns on desktop, one on a phone; the wide cards take a full row.
  **Every card is a door into the tab that owns it**, and nothing on Home is
  editable. Most cards are a link end to end; **a card that names people or holds
  its own controls carries a header chip instead** ("Open Travel", "Open Stays"),
  because a link can't nest inside a link — that's what makes a person on Home
  reachable at their profile, and it's why the hover lift is scoped to cards that
  really are links. A card with nothing to say is **absent**, not
  empty, so a brand-new trip reads as calm rather than broken. During
  **planning** the cards are:
  1. **Needs attention** — the trip's warnings, one row per nudge, grouped by
     the category they already carry (there are no severity levels). Each row
     links into the tab that fixes it. Absent when nothing is wrong — which is
     always the case in preplan, where there are no warnings by design.
  2. **Money** — **one bar, not two**. The target is the axis, the plan's Cost is
     the fill (it takes the headline figure, because it moves whenever someone
     adds an activity), and the target and the pledged total are **marks** on the
     same axis. The axis runs to whichever of the three is largest, so an
     overshooting plan pushes the target mark inward rather than pinning it at
     the end. With no target there is no axis at all — just the figure, and an
     invitation to set one shown only to someone who may. Over target, the figure
     and the fill take the warning tone. Links to Finances, which keeps the
     breakdown.
  3. **Plan coverage** — how many trip nights no confirmed stay covers, and how
     many days have **nothing on them**, and beneath that the **coverage strip**
     (below) drawing the same two facts day by day. Any confirmed, dated item
     counts, places included: a place on the itinerary is something planned for
     that day, and counting only activities made this line disagree with what
     the Events tab shows for the same day. An open-ended or undated trip says
     its coverage can't be counted and draws no strip. This is the **one Home
     card that is not itself a link** — its days are selectable buttons, which
     cannot live inside an anchor — so the door into Stays is an explicit chip
     in its header.
  4. **Suggestions** — role-dependent, and absent when that person has nothing.
     Someone who approves sees everything waiting on **them**; everyone else sees
     their own proposals and what they're waiting for.
  5. **Chat** — the last messages of the General channel with their author and a
     relative time, plus the unread count across every channel. System log lines
     are left out, exactly as they're left out of unread counts.

  During **preplan** the trip is still two open questions, so the cards are:
  1. **Waiting on** — who hasn't voted yet, by name, and on which of the two
     questions. Voting is single-choice per person per kind, so this is
     participants minus the people who hold a vote of that kind — and a kind
     nobody has proposed anything for isn't a question yet, so nobody is waited
     on for it. Absent once everyone has voted on everything.
  2. **Where it stands** — the leading date range and the leading vision, each
     with its vote count and its margin over the runner-up. A shared lead says
     *"tied at 3 votes with 1 other"* rather than claiming a front-runner;
     proposals with no votes yet still say how many are in the running.
  3. **Members** — who's in, with the count. **Pending invitations are counted
     apart from the roster** (nobody has said yes yet) and, as in the members
     rail, are only named to someone who may invite.
  4. **Chat**, as in planning.
  A trip in its **first hour** has no proposals at all, and that silence must
  read as an invitation rather than a broken page: in place of "Where it stands"
  it gets one card naming the two questions the stage exists to answer, linking
  to Dates. It is the one card that renders *because* there is nothing.

  While the trip is **on course** the cards answer the questions you'd ask
  standing there:
  1. **Right now** — the activity underway: the one that has started, hasn't
     ended, and started most recently (an item with no end runs to the end of
     its day). All-day items are never "right now". Absent when nothing is on,
     and Today leads instead.
  2. **Today** — today's activities, all-day first and the rest in time order.
     Places are left out: a place spans days and would head every one of them.
     This card renders **even when it's empty** ("Nothing scheduled — a free
     day"), because mid-trip that silence is the answer.
  3. **Arrivals & departures** — who lands or leaves today or tomorrow, by name,
     with the time when they gave one. Absent when nobody is moving.
  4. **Tonight** — the confirmed stay covering tonight, with its address. There
     is no directions link (the app has no map integration). **Nothing booked
     takes the warning tone** rather than being absent — a night with nowhere to
     sleep is the most important thing on the screen — and only someone who may
     add a stay is told to.
  5. **Chat**, as in planning.

  A **finished** trip is summed up:
  1. **Planned total** — what the trip was *planned* to cost, against the target,
     with the same one-bar axis planning uses and the per-person share. The app
     tracks planned cost and has no idea what anyone actually spent, so the card
     is labelled *planned* and says so: *"Money shown is planned, not logged
     spending."* Nothing on Home ever says "spent".
  2. **Best loved** — the itinerary item with the best reaction balance
     (positives minus negatives), so something everyone liked beats a divisive
     crowd-pleaser, with the reactions people actually picked. Absent on a trip
     with reactions switched off, and absent when nothing came out net-positive
     — there is no "least disliked" award. Reading reactions here is fine even
     though nobody may *add* one to a finished trip, so the card offers no
     picker.
  3. **Photos** — a mosaic of the stays' photos. Absent when there are none.
  4. **Trip totals** — days, activities, places, stays with their nights, people,
     the planned total with the per-person share, and reactions (that last tile
     absent when reactions are off).
  5. **Who came** — the roster, with how long each person was there. That count
     comes from the travel plan they shared and is **blank for anyone who never
     answered**; an arrival with no departure is read as staying to the trip's
     end, and someone who is *already there* is counted from the trip's own
     start. Links to Travel, which keeps the plans themselves.
  There is no chat teaser on a finished trip — it's over, and the totals are the
  last word.
- **"What you can do" closes every phase** — the one teaching block on Home, and
  the opposite of *Needs attention*: that card says what's wrong with the
  **trip** and clears when the data changes; this says what **this person**
  hasn't tried yet and clears when they do it.
  - Every row obeys **capability × novelty**: it shows only if this reader may
    do the thing (their role, the trip's phase *and* the trip's settings all
    allow it) and they haven't done it yet. Nobody is ever told to do something
    they can't: no "react to…" on a trip with reactions off, no "suggest…" where
    suggestions aren't allowed, nothing about money while finances are locked.
  - **Roles are partitioned, not stacked.** An organiser (author or guide) is
    offered the organiser's verbs, everyone else the member's; neither list is a
    superset of the other. **Never more than three rows.** Each is a link into
    the tab where the thing is done, with an optional count.
  - Preplan offers a member *propose dates · vote on the vision · say hello in
    the chat*, and an organiser *invite the rest of the group · lock in the
    dates* (only once everyone has voted, and only the author may) *· write the
    vision yourself* (only while nobody has). Planning offers a member *suggest a
    place to stay · react to the activities · share your arrival*, and an
    organiser *set a budget target · review the suggestions waiting on you ·
    invite the rest of the group*. While the trip runs the same lists shrink to
    *share your arrival · react* and *review suggestions · set a budget target*.
  - A **finished** trip offers nothing, and that is the models talking rather
    than a gap: nothing may be added to a finished trip, so its stays can't take
    new photos and its items can't take new reactions.
  - **It is the one card on Home that renders with nothing in it.** "You're all
    set." is what the block is aiming at — it empties itself as somebody learns
    the app — so emptiness is an achievement, stated, rather than an absence.
  - **It can be hidden**, and that is a preference of the **person**, not the
    trip: hiding it hides it on every trip they're on. A hidden block leaves one
    quiet line saying so, and only while it is actually hiding something. It
    comes back from **Settings › Appearance**, and the "Hide tips" control on the
    card posts to the same place — a **third exception** to "Home shows, tabs
    do", on the same grounds as the phase cards: no tab owns a user preference.
- **Home is also where the trip's phase is changed**: the preplan "Start
  planning" card and the lifecycle prompts ("The start date has arrived — ready
  to begin the trip?", "…wrap it up?", "Reopen it…") sit under the hero, and
  nowhere else. They are author-only (guides too, where the trip allows it).
- **Every other panel states the trip through a compact trip control** — on
  mobile a sticky bar under the app header (trip photo, name, phase dot + label,
  and a "Home" chip), on desktop the sidebar's trip block, which is highlighted
  while you're on Home. That control is the **only** route to Home: Home is not a
  sidebar nav row and takes no slot in the mobile bottom bar.
- **Every panel but Home opens with its own heading and one line saying what the
  section is for** — written for someone deciding whether this is the tab they
  want. The heading normally reuses the nav's own label so the two can't drift;
  a tab may override it where the nav has to stay short (the nav row says
  **Travel**, because the mobile bar has five slots at 390px, while the panel is
  titled **Arrivals & Departures**). Home is the exception: its hero already
  names the page.
- **Two ways to create one** (buttons on the vacations index): **"New vacation"**
  (dates + description now → starts in *planning*, the normal flow) or **"Start an
  idea"** (dateless → starts in *preplan*, where the group decides dates and a
  vision by vote). See *Preplan* below and `VACATION_LIFECYCLE.md`.

### Preplan (the "idea" stage)

- A dateless trip where the group figures out **when** and **what** before
  committing. It uses the **normal vacation page** (same header + members side
  panel), just with fewer tabs: **Home**, **Dates**, **Vision**, **Finances** and
  **Chat** — the itinerary, stays and travel tabs are hidden (so no
  date-dependent code runs on a dateless trip), while Finances stays, because a
  budget and pledges don't need dates. Members management (invite,
  promote/demote guide↔tourist, remove) works as usual from the side panel.
- **Anyone (including tourists) gets one proposal each** for the dates and one for
  the vision. In each panel, **your own proposal is an editable card** (a form —
  empty to create, pre-filled to edit) shown at the top; **everyone else's are
  read-only cards you vote on** — date proposals render as two calendar pages + a
  day count (+ the proposer's avatar and an optional short note), visions as text
  cards. **Editing your proposal resets its votes** (people voted on a different
  thing). Voting is **single-choice** — one vote per person per kind, per trip;
  re-voting moves it, clicking your pick again removes it. (Models: `DateProposal`,
  `Vision` — one per user per trip — `Vote` + the `Votable` concern.)
- Each panel shows a **turnout tally** ("3 of 5 people voted on the dates") and a
  **👑 crown** on the current leader (the proposal with the most votes; shared on a
  tie, none at zero). Date proposals also show the span broken into **weekdays**
  and **weekend days**.
- The **author locks in** the winning date range (sets the trip's dates) and the
  winning vision (becomes the `description`). Once both are set, **"Start
  planning"** (`begin_planning`, author-only) moves the trip into normal planning.
- Invites, joining/leaving, and the general chat all work as usual in preplan;
  thread creation is disabled until planning. Preplan trips list with a **"Dates
  to be decided"** line and an **Idea** status badge.
- The **coverage strip** on Home and Events uses that same day-strip language:
  weekday letters, hatched weekends, today's underbar and month seams, over its
  own payload (the night's stay and what's planned). On a long trip it **scrolls**
  rather than squeezing every column flat, and **opens on today** while the trip
  is running. Every column keeps its day number; on a dense strip the weekday
  letter is dropped instead, except on the 1st, Mondays and today.

- The trip page's **members rail** is a full-height column on desktop, always
  shown — it used to fold away, and no longer does. On mobile it's the "Members"
  sheet. Each row shows the person's **role**, one short line about their
  **travel**, and a **⋮ actions menu**. That line leads with the arrival and only
  lets the departure speak when the arrival has no date — *"Arrives Sat, Aug 1 ·
  14:20"*, *"Already there · leaves Sat, Aug 8"*, *"Here the whole time"*,
  *"Leaves Fri, Aug 7 · no arrival yet"*. An answer and a silence never look
  alike: answers are upright with a solid glyph, and only *"No travel shared"* is
  italic and muted. The reference is deliberately left off — the rail is too
  narrow, and the number is on the card — view profile, message,
  promote/demote, remove — gated by the same permissions as before. **The
  person's side of the row is one link to their profile** (a gentle fade on
  hover, no underline — the same treatment as the friends page); the ⋮ menu sits
  outside it and stays separately clickable. Pending invitations are listed below for anyone who can invite.
- Other users join as **members** via memberships (see below). "Participants" =
  author + accepted members; only participants can view the trip.
- **Roles & permissions** (`role_of` → `:author` / `:guide` / `:tourist` / nil):
  - **Author** — full control: edit/delete the trip, invite anyone, promote
    members, manage all content, and drive the lifecycle.
  - **Guide** (co-administrator) — manage events/stays/finances and invite
    tourists; approve or reject tourists' suggestions.
  - **Tourist** — plain member: can **suggest** events/stays (which guides
    approve) and react, but not directly manage content.
  - Everyone (any participant) can react to events and propose suggestions.
- Only the author can edit the vacation itself, delete it, invite guides, and
  change roles (`can_administer?`).

### Memberships (invitations)

- A membership places a user in a vacation. Like a friend request it starts
  **pending** (an invitation) and becomes **accepted** when the invitee joins.
- Guides may invite only tourists; the author may invite either role. You can
  only invite your own friends.
- No invitations can be sent once the trip is **finished**.
- The invitee accepts (joins) or declines (removes the invitation). The author
  can remove members or cancel invitations; a member can remove themselves
  (leave / decline). **Losing a membership takes that person's pledge and their
  travel plan with it**, however it ends — removed by the author, left
  voluntarily, or the account deleted — so Funds never counts money from someone
  who isn't on the trip, and Arrivals & departures never shows a boarding pass for
  one. See Finances.

### Lifecycle (planning → on course → finished)

A trip has a **status**; transitions are author-driven and manual — dates only
gate whether a transition is allowed, they never flip the state automatically.
Full rules live in [`VACATION_LIFECYCLE.md`](VACATION_LIFECYCLE.md). Summary:

- **Planning** (default) — before the trip. Normal editing; members react freely.
- **On course** — Home switches to what's happening (see above); **newly
  created** events must be scheduled in the future (existing events stay
  editable), and reactions are allowed only on events that haven't happened yet.
- **Finished** — content becomes read-only, the **date range is locked**, and
  Home sums the trip up. **No phase adds a tab of its own**: the old "Now" and
  "Summary" tabs were absorbed by Home's per-phase cards, and a link to either
  lands on Home.
- **Transitions are always available to the author in the right state** — they
  can start or finish whenever (leaving early, or coming home sooner than
  planned); the dates never *gate* a transition, they only drive how insistently
  the trip page prompts for it. The author can also revert on-course → planning
  and **reopen** a finished trip back to on-course (the way to change its dates or
  plan again). When a start/end date has arrived or passed, the contextual prompt
  turns primary ("ready to begin?" / "wrap it up?"); otherwise it stays a quiet
  optional action ("Start early").

## Trip settings

- Each trip has an **author-only** config window (a gear in the trip header →
  settings page) whose preferences alter how the modules behave. Stored as columns
  on the vacation.
- **Lock finances when the trip starts** (`lock_finances_when_started`, default
  **on**) — budget and pledges become read-only once the trip is on course (via
  `finances_editable?`; finished is always read-only).
- **Lock the itinerary when the trip starts** (`lock_itinerary_when_started`,
  default **off**) — events and stays become read-only once on course (via
  `itinerary_editable?`).
- **Lock travel when the trip starts** (`lock_travel_when_started`, default
  **off**) — members' arrival/departure plans become read-only once on course
  (via `travel_editable?`).
- **Allow suggestions** (`allow_suggestions`, default **on**) — when off, only
  managers add content; tourists can't propose (gates `can_add_content?` for
  non-managers).
- **Reactions enabled** (`reactions_enabled`, default **on**) — when off,
  `reactable?` is false everywhere, hiding the react controls and refusing the
  endpoint.
- **Anonymous pledges** (`anonymous_pledges`, default off) — set here (see
  Expenses & finances).
- **Currency** (`currency`, default **EUR**) — the currency all money is shown in,
  from a curated set (EUR, USD, GBP, CHF, JPY, CAD, AUD). Amounts render through
  the `money` view helper / `Currency.format`, never a raw `number_to_currency`.
- **Who can invite** (`invite_policy`, default **author + guides**) — `author_only`,
  `guides`, or `everyone` (any participant); gates `can_add_members?`. Inviting
  someone *as a guide* additionally needs the appoint-guides setting.
- **Guides can drive the lifecycle** (`guides_manage_lifecycle`, default **on**) —
  lets guides start/finish/revert/reopen the trip (`can_manage_lifecycle?`).
  Locking-in preplan dates/vision and deleting the trip stay author-only.
- **Guides can appoint guides** (`guides_appoint_guides`, default **off**) — lets
  guides promote members to guide and invite people as guides
  (`can_appoint_guides?`). Demotion stays author-only.

## Events

- An **event** is an itinerary item belonging to a vacation, of **kind**
  **activity** or **place**. It has a name, an **optional emoji — any of them**,
  and an optional location,
  optional expected price, and optional description.
- **Picking an emoji has three ways in**, because none of them reaches everybody:
  - **Eighteen quick picks** for the common case — a tap, and tapping the chosen
    one again clears it.
  - **"All emoji"** — a searchable grid of all 1914, by their Unicode names
    ("pizza", "seal"). There is deliberately no OS-panel shortcut here: **the web
    has no API to open the macOS or Windows emoji panel**, so an app that relies
    on the reader knowing ⌃⌘Space has excluded most of them. It opens under the
    field on desktop and takes the sheet over on a phone, the same language the
    location picker uses.
  - **The field itself**, which accepts a paste and on a phone opens the
    keyboard's own emoji key.
  Only an emoji is accepted, so a typed word can't end up where an icon belongs.
  A glyph may be several codepoints (👨‍👩‍👧‍👦 is seven), so the field holds 16
  characters rather than 16 emoji.
- **Every event and stay records its creator** (`created_by`, set when added). A
  confirmed item shows a muted **"Added by <name>"** line on its card and at the
  foot of its detail sheet; while it's still a pending suggestion the **"Suggested · <proposer>"**
  chip stands in for it (the same person), and the byline appears once approved.
  Legacy items with no recorded creator show nothing.
- **A place is a *container* — a multi-day segment of the trip** (a destination
  like "Rome, Aug 2–4") that holds **activities**. **Activities** are the things
  you do. Places and activities have separate **"Add place" / "Add activity"**
  entry points and kind-specific forms; kind is fixed at creation (you can't flip
  one into the other).
- **Nesting is one level and optional:** an activity may be grouped **under a
  place** or stand on its own. The form's **"Part of a place" selector** lists the
  trip's places with each one's emoji, name and dates, so you pick a segment you
  can recognise rather than a bare name; on a trip with no places yet the field is
  shown *disabled* ("No places in this trip yet") rather than hidden. A
  place can't be nested in another place, and an activity can't contain anything.
  Deleting a place **cascades** to its activities (the remove confirm says so).
- **Scheduling:** a **place** is a segment of the trip — a **From/To date range**,
  and **optionally times**. Without a time it starts at midnight, so everything
  that day sorts beneath it and reads as happening *inside* it; "Frankfurt, 09:00
  – 18:00" sorts between the breakfast before it and the dinner after. A place
  with no times stays all-day and keeps its "N days" span. A place never rolls
  over into the next day the way a late activity does, so an end before its own
  start is simply backwards — the form refuses it as you type (a native
  validation message on the To time), and the server refuses it too. An
  **activity** is a **day and, optionally, a time** — and the time is what decides
  which it is. There is no "all day" switch: `all_day` is *derived* from the time
  being blank, so a control can never contradict the fields beside it.
  - **No date** — unscheduled.
  - **A date, no time** — one whole day. It has no end, and the form doesn't offer
    one: something spanning days without times is a *place*.
  - **A date and a time** — a moment. It may also carry an **end time**, which is
    simply another optional time field: blank means no end. An end that isn't
    after the start is read as **the next day**, so a night out is 22:00 → 01:00
    with no second date to fill in. (The cost, taken deliberately: a timed
    activity can't run past a second midnight — that length without a break is a
    place.)

  Clearing the time turns a timed activity back into a whole day, and drops the
  end with it. There is no mode selector and no duration field: the form is three
  optional inputs, each of which either has a value or doesn't. All event dates must fall within the vacation's range (a hard
  rule). **An activity grouped under a place must *begin* within that place's
  dates — or its *hours*, when both the place and the activity carry a time** —
  also a hard rule. Only the start is measured: an activity that runs past the
  end of its place (dinner outlasting the afternoon in town) is ordinary and is
  tolerated with no warning. An activity with no time of its own is always
  measured in whole days: it begins at midnight, which no timed place would
  contain.
- **Date/time pickers are bounded** to the relevant range so you can't pick out
  of it: places to the trip's range, activities to the trip's range — or, when the
  activity is **part of a place**, to that **place's range** (updated live as you
  change the "Part of a place" selector). Open-ended trips only bound the lower
  end. A place that carries **hours** bounds the activity's *start time* too, as
  long as it begins and ends on the same day — across days its hours bound only
  the first and last, which a single min/max can't express, so the server does
  that check alone. The activity's end is never bounded by its place. In the start/end **date** pairs (places and stays), the end
  picker can't be set before the start, updated live; on a place the *times* are
  ordered the same way, so a same-day "18:00 → 09:00" is refused in the form.
- **Containment can still drift after the fact.** A place's own dates can be
  narrowed even if children then fall outside; such an activity still shows, is
  flagged with an **"Outside <place>'s dates"** badge (**"hours"** when the place
  is timed), and is counted in a
  **Schedule** warning — so you can realign it or widen the place.
- Likewise, an event **or stay** whose dates fall outside the **trip's** range
  (after the trip is narrowed) carries an **"Outside trip dates"** badge — a red
  ⚠ chip on the card (a tinted banner in the detail sheet) whose hover explains
  the range and the fix — in addition to being
  counted in the **Trip dates** warning.
- The Events tab is **one chronological day-grouped list** of full-width cards (no
  left gutter or rail — each card carries its own time). Each **day is a collapsible
  dropdown** (a header showing the weekday, date and an item count; days start
  expanded) holding that day's cards; there's also a
  collapsible **"Not scheduled"** bucket for undated items. **Multi-day items are
  filed under their start day** — a place spanning Aug 2–4 lives in the Aug 2
  dropdown (its card shows the full range), so collapsing a day hides what
  *starts* that day. **Collapse all / Expand all** buttons in the tab toolbar
  open or close every day dropdown at once (place cards keep their own state).
- A **place** appears at its start date as a **collapsible card** (nested inside
  its day dropdown): the header is the place's own info (with react/edit), and its
  **activities are listed inside the card body** (with a count + running total and
  an "Add activity" action), toggled by a chevron. **Loose activities** (no place)
  sit in the same timeline among the places, ordered by date — they're
  first-class, not segregated into a bucket.
- The **kind** is shown by a faded background watermark on the card (amber bolt
  for activities, green flag for places). Each event shows an **emoji**; when none
  is set it falls back to a kind default — a 📍 pin for an activity, a 🚩 flag for
  a place.
- While a trip is **on course**, a **newly created** event must start in the
  future; **existing** events can be edited freely (you might be tidying up what
  already happened mid-trip).

### The coverage strip

A picture of what the trip has booked and planned, **one column per trip day**,
on the trip's **Home** (inside Plan coverage) and at the top of the **Events**
tab, above the itinerary. It draws exactly what Plan coverage's sentence counts,
so the two can never disagree.

Each column stacks two tracks:

- **The night bar** — the night *starting* that day. **Covered** when a
  confirmed stay includes it, an **open hole** (dashed, in the danger tone) when
  none does, and **not applicable** on the trip's last day, which needs no night.
  A **suggested** stay covers nothing, and a stay reaching outside the trip
  covers only the nights inside it.
- **The activity block** — filled, with up to three dots for roughly how much,
  when the day carries confirmed, dated items; an empty dashed outline when it
  carries none. A multi-day item counts on every day it spans. Absence is a
  shape you notice before you read anything.

Beneath each column is its day number. **Three densities by trip length**: up to
12 days it is roomy; 13–20 the gaps narrow and the block shortens, but the
numbers survive; from 21 the numbers go, the block shrinks, a gap opens between
weeks and a **month rule** beneath does the labelling instead.

**Hovering** a column (or reaching it with the keyboard) pops that day above it:
the date, the night's stay — its name, "no stay booked for this night" or "last
day — no night needed" — and the day's items with their times, or "Nothing
planned". **Clicking or tapping selects** the day instead: the column takes a
ring and the same content opens in a panel below the strip, and **stays** open,
which is what makes a day with six activities reachable on a phone. Clicking the
selected day again, or the panel's close control, puts it away.

The strip is a row of buttons, so it works without a mouse: it takes **one tab
stop**, the arrow keys (and Home/End) walk the days, and Enter or Space selects.
Each column's accessible name states the whole day, because the drawing says
nothing to a screen reader.

An item's row links to the item. On **Home** that is a full navigation, landing
on the Events tab with the item's sheet open ("Home shows, tabs do"); on the
Events tab it opens the sheet in place. On Home, "Nothing planned" is itself a
door into Events.

### Detail sheets (events & stays)

- Every event and stay has a **read-only detail sheet** any participant can open
  (author or accepted member of any role), whether or not they may edit it — the
  card only exposes editing, so before this non-editors couldn't open an item at
  all. The **card title opens it for everyone**.
- It shows the item's full data (location, schedule, price, description; a stay
  adds its photo gallery; both show their **reactions**; a pending suggestion
  keeps its "Suggested · <proposer>" chip). **Edit/Remove** — and
  **Approve/Reject** on a pending suggestion — appear only for those allowed,
  mirroring the card. Editing/removing is available from **both** the card and
  the sheet.
- **The detail is a sheet over the trip page**, never a page of its own (bottom
  sheet on mobile, centred modal on desktop) — the trip shell (trip bar, sidebar,
  bottom bar) stays put, on the Events tab that owns the item. **Edit** inside the sheet replaces its content with the
  form in place; saving closes it and refreshes the itinerary. The sheet never
  opens a second dialog on top of itself: the gallery swaps the sheet's body for
  a photo pane, and the reaction picker expands in place instead of in a modal.
- The sheet is composed as **identity → status → facts → notes → reactions →
  provenance**, with the actions pinned to the bottom:
  - Its **header** is identity only: a tinted glyph tile (round for an activity,
    squared for a place or a stay — a container reads as a container) beside the
    name, and a small-caps line saying what this is and the context that defines
    it — *"Activity · in <place>"*, *"Place · <date range>"*,
    *"Stay · <check-in> → <check-out> · N nights"*. This replaces the old
    "Activity"/"Place" chip.
  - **Status markers** — awaiting approval, outside the trip's dates, outside its
    place's dates (or its **hours**, when the place has them) — are tinted banners
    directly under the header.
  - The facts sit in **one bordered card** with hairline rows: schedule (with a
    muted weekday/duration sub-line), the location, and the costs (one line per
    cost, then a total in the accent colour).
  - The **location row is a toggle** — activating it expands the map and its
    "Open in …" buttons inside the card, activating it again collapses them. It
    starts **collapsed**.
  - **Reactions collapse to one row**: the reactions people picked with their
    tallies, or "No reactions yet", plus a **React** button that opens the picker
    in place (positives left, negatives right under a dot-marked **POSITIVE** /
    **NEGATIVE** header, tallies inline). The button is absent for anyone who may
    not react.
  - **Who added it** is a small avatar and one muted line at the very bottom of
    the body — omitted for a pending suggestion, whose banner already names its
    proposer.
  - **Edit/Remove** — or **Approve/Edit/Reject** on a suggestion you may approve —
    sit in a **sticky footer** below the scrolling body, so they stay reachable
    however long the sheet gets. They are large, full-width touch targets, and
    they **disappear while the photo pane is showing**: those actions belong to
    the item, not to the photo.
- **A sheet omits what isn't there.** No location, no cost, no notes means those
  rows simply don't render — the sheet is shorter rather than padded with "No
  location given" placeholders. Instead, someone who **may edit** the item gets a
  dashed **shortcut chip per missing fact** — *+ Date*, *+ Location*, *+ Cost*,
  *+ Notes* for an event; *+ Location*, *+ Price*, *+ Notes*, *+ Photos* for a
  stay (whose dates are mandatory, so it never lacks them). A chip just opens the
  item's ordinary edit form — the same one the footer's Edit opens; there is no
  inline editing. Fill a fact in and its chip is gone.
- **A pasted link lands in the same place.** Opening `/events/:id` or
  `/stays/:id` directly — from a map marker popup, a mention or a shared link —
  shows the trip page with that sheet already open, not a separate page; the
  address bar then reads as the trip's. The same holds for every trip-scoped
  **form** URL (add/edit an event or stay, your travel, the trip's own edit
  form): trip content is only ever seen over the trip.

### Suggestions (events & stays)

- Any participant can add itinerary content while the trip is editable. A
  **manager's** (author/guide) addition is **confirmed** outright; anyone else's
  arrives as a **suggestion** awaiting approval — the tab's "Add" button reads
  "Suggest" for them.
- Suggestions render **inline** in the timeline/list (in date order), marked with
  a muted **"Suggested · <proposer>"** chip and a dashed border. A per-tab
  **All / Approved / Suggestions** filter shows or hides them.
- A **guide/author** sees **Approve** (confirm it) and **Reject** (remove it) on
  each suggestion, plus a **pending-count badge** on the Events/Stays tab. The
  **proposer** can edit or withdraw their own suggestion until it's approved.
- **Adding an activity under a still-suggested place approves that place too** — a
  confirmed activity can't live inside an unapproved container. When a manager
  uses "Add activity" on a suggested place, the form **warns** that submitting will
  approve the place and asks to confirm. A manager who doesn't want that can use
  the **"Suggest activity"** button on the place instead: the activity is added as
  a suggestion and the place stays suggested.
- **Suggested items don't count as real plan**: they're excluded from budget
  totals and don't cover nights for the stay warning until approved.

### Reactions (events & stays)

- Both **events and stays** can be reacted to (a shared, polymorphic mechanism —
  the `Reactable` concern + `Reaction` model). Participants leave **one reaction
  per item** — positive or negative, never both and never several. Choosing
  another switches it; choosing the current one removes it.
- Each type draws from **its own fixed catalog**, grouped by polarity:
  - **Events** (about activities): positive — Fun, Relaxing, Entertaining, Worth
    it, Beautiful; negative — Boring, Tiring, Repetitive, Overrated, Pricey.
  - **Stays** (about accommodation): positive — Cozy, Clean, Pretty, Spacious,
    Central; negative — Dirty, Cramped, Ugly, Noisy, Unsafe.
- The card shows positive/negative **counts + reactor avatars** (up to 4, then a
  `+N` tile). The picker lives in a modal opened from the card, offering that
  item's catalog.
- The **detail view** shows the full **breakdown**, split into **Positive** and
  **Negative** groups: within each, every specific reaction that was left (emoji
  + label) with the reactors' avatars **and names**, plus the overall 👍/👎
  totals — so you can see not just how many liked it but which reaction each
  person gave. You can react from the detail *sheet* too, where the reactions
  collapse to a single row and **React** expands the picker in place rather than
  in a modal, as two polarity-labelled columns; picking one updates both the sheet and the card behind it, and
  leaves the picker open so a second thought is one tap away.
- **When you can react** (`reactable?`): never once the trip is finished; during
  planning on anything; while on course only on things that haven't happened yet
  — for an event, one that hasn't started (unscheduled counts as not-yet); for a
  stay, one you haven't checked into (start date still in the future).
- Reacting updates just that item's card in place (Turbo Stream, no reload).
- The **negative-mood trip warning** counts **event** reactions only (it's about
  the itinerary), not stay reactions.

## Stays (accommodation)

- A **stay** is a place the group lodges at for part of the trip, with a name,
  optional address/description, check-in (start) and check-out (end) dates
  (dates only), and an optional price.
- Price is either a flat **total** or **per night** (`per_day`); `total_cost`
  and `nights` derive the cost (a same-day stay counts as 1 night).
- The Stays tab lists full-width stay cards grouped into **collapsible check-in-date
  sections** (weekday + date + count), the same header style as the events timeline.
- Stays can have a wide **cover photo** (a banner at the top of the stay card and
  its detail sheet) plus any number of extra **photos** of any shape, shown as a
  scrollable gallery strip below the banner. If there's no cover, the first extra
  photo is promoted to the banner. Clicking any gallery photo opens it full-size
  with prev/next arrows (and ← / → keys) to page through the set, as a **photo
  pane** that replaces the sheet's body (with a position indicator and a single
  "Back to details" button; Esc steps back to the detail rather than closing the
  sheet).
- Stay dates must fall within the vacation's range.
- Tourists can **suggest** stays the same way they suggest events (see
  *Events → Suggestions*); suggested stays don't count toward the budget or
  cover nights until a guide approves them.

## Maps & locations

- **A location is two things: a name you own, and a point on the earth.** They are
  edited in one field but they are not one value — which is why typing no longer
  destroys a pin. Every form with a location renders the same component
  (`maps/_location_field`): activity/place, stay, and both travel legs.
  - **Search** as you type, as before. Accepting a suggestion sets both the name
    and the point — the one deliberate re-decision of both, and the only
    destructive path left.
  - **Or point at it.** A map opens under the field on desktop, pushing the form
    down rather than covering it; on a phone it takes the sheet over as a step and
    hands it back. A crosshair sits fixed at the centre and you move the map under
    it; tapping only moves the map, and **"Use this spot" is always the commit**.
  - **A dropped pin is offered a name, never given one.** While you are deciding,
    the panel says what is nearest the crosshair; once pinned, an unnamed pin
    **captions itself** with that ("Pinned here · Rua do Norte 42") and offers it
    as a chip — *Name it "…"? or leave it unnamed*. Declining costs nothing, since
    the caption already says where it is.
  - **A pin never writes in the text field**, and **editing the text never drops
    the pin** — typing is relabelling, not re-locating. So "your words for the
    place, the map's fact about where it is" is finally expressible.
  - **Four states, told apart by structure:** pinned from search · pinned and
    unnamed (the trailhead) · pinned and then named · **text only**, which shows a
    dashed row saying there is nothing to put on the trip map. That last one is
    common and is not an error — the consequence is stated once and never repeated
    as a warning.
  - **Where the map opens**, in order of how much it knows: this field's own pin ·
    the *other* field's pin on the same form · the trip's own centre of gravity ·
    the world. So on the travel form the **departure map opens on the arrival
    pin** — leaving from where you landed is the common case — with that pin drawn
    in cyan for reference while you decide.
  - **Only one picker is open at a time** on a form with two location fields. Two
    open panels would be two crosshairs and two "Use this spot" buttons with
    nothing saying which belongs to which leg.
  - **Two objects, two clears.** The **×** on the pinned row removes the pin and
    keeps the name; the field's own clear removes the name and keeps the pin.
  - A **picker pin is hollow with a crosshair** — *being decided*. The Map tab's
    pins are filled and carry an emoji — *they exist*. Same family, opposite fill.
- Events and stays carry an optional **location/address** with **coordinates**.
  Typing in the location field brings up **autocomplete suggestions** (place
  search); picking one fills the text and stores the latitude/longitude. Editing
  the text afterwards clears the coordinates so a pin never disqualifies its
  label.
- Geocoding runs through a **provider abstraction** (`Geocoding`) for both
  directions — `search` for typing, and `reverse` for "what is at this point",
  which only ever *offers* a name for a dropped pin. Both are cached and behind
  the auth-only `/geocode` proxy; reverse rounds its cache key, since two pins a
  metre apart are the same street. So the search
  provider is swappable in one place. The active provider is **Photon** (OSM-based,
  good POI/landmark coverage, no API key); lookups go through a cached, auth-only
  **`/geocode` proxy**. Tests use a network-free stub. This is **independent of the
  map tiles** (still MapTiler) — the geocoder and the tile source are separate.
- Anything with coordinates shows a **map** behind the location line of its
  detail sheet. Maps render with **Leaflet**; the tile provider is centralised in
  one helper (also swappable).
- The basemap **follows the reader's theme** — a dark style for the five dark
  themes, light for the two light ones (`User::DARK_THEMES`). A bright map inside
  a dark shell was the one part of the tab that never looked like it belonged.
- A planned trip has a **Map tab**, and there the **map is the page** — no
  heading, no card, no padding. It fills the content column and every control
  floats in a corner the map can spare, so the centre where the pins are is never
  covered. Preplan trips have no events or stays, so they have no Map tab.
  - **Four kinds are plotted**, colour-coded to the `--kind-*` tokens the pins
    must match: **places** (green), **activities** (amber), **stays** (indigo) and
    **travel legs** (cyan, 🛬/🛫). Each pin's popup names it and links to its
    detail sheet, with turn-by-turn directions.
  - **The legend *is* the type filter.** One control per kind: the dot is the
    colour key, the count says how many overlap the current date range, and
    tapping turns the kind off. Off is a **hollow ring in the same hue** — greying
    it out would destroy the colour key exactly when the pins are gone. Arrivals
    and departures share one "Travel" chip. Below `sm` the labels drop and the dot
    and count remain.
  - **The date range is a day scrubber** — one cell per day of the trip, each
    showing up to three dots for the kinds that overlap it. A tap **outside** the
    range moves the nearer end to that day; a tap **inside** collapses the range
    to that day alone. So two taps reach any range. Under the track sit
    **presets** — *Whole trip*, *Today*, *Today + tomorrow* — as shortcuts to
    ranges the cells can already express; the last two appear only while the trip
    is actually running, and *Today + tomorrow* drops on the final day, where it
    would just be *Today*. A preset lights up whenever the current range matches
    it, however that range was reached. The
    cells share the width on a short trip and **scroll** on a long one rather than
    shrinking — they never go below a tappable size — and the selection is kept in
    view when something other than a tap moves it. Each cell shows its **weekday
    letter** and day number, **weekends are hatched**, **today** carries an accent
    underbar, and the **1st of a month** opens a seam with a month chip above it,
    over a proportional month rail. This is the same day-strip language the Events
    coverage strip uses.
  - **Matching is by overlap, not by start.** A range of Aug 2–4 keeps a stay that
    began on the 1st and an activity still running from the night before — most of
    what is on this map is a span, not a moment.
  - **Selecting a single day draws that day's route** — its timed stops joined in
    the order you reach them, each leg labelled with its distance. Only ever for
    one day: a line across a whole trip is spaghetti. Only *moments* are stops
    (timed activities and travel legs); a place or a stay is a span you are
    **inside** for days, and threading a line through them would draw a journey
    nobody makes.
  - **The distance is stated, never judged.** Whether 6km between two activities
    is a problem depends on whether you mean to walk it or drive it, and the app
    has no idea — so it reports the number. There is deliberately no "these are
    too far apart" warning: every other entry in *Needs attention* is a fact the
    app knows for certain, and one guess among them would cost the rest their
    credibility.
  - **"Where am I"** puts you on the map, with a circle showing the reading's own
    accuracy rather than a bare dot claiming a precision a phone indoors doesn't
    have. Asked for **on a tap, never on load**, and the position stays in the
    browser — it is never sent anywhere.
  - **Pins that land on each other group into one disc**, showing how many and
    ringed by the colours of what is inside it, so *"a stay and two activities"*
    reads before you touch it. Grouping is by **screen distance**: two things
    250m apart are one blob at city scale and two pins in the street.
  - **Tapping a group opens it where opening means something.** Several things
    near each other **fan out** around the spot and stay out until you tap the
    map — zooming cannot do this job, because things at the *same* address never
    separate at any zoom. Several things at *one* address instead open as a
    single **popup listing each**, with its own link and directions.
  - **A list says what the filter caught.** Closed by default — the map is what
    you came for — and opened from a **"Show what's in range · N"** chip. *In
    range*, not *here*: the count includes items the map has nowhere to draw, so
    calling them "here" would contradict the row that admits them. With nothing
    in range the chip disappears rather than offering an empty panel; a list the
    reader already opened stays open and says why it's bare. On desktop it
    floats over the right edge, so closing it gives the map its full width back
    rather than leaving a dead column; on a phone it sits directly on the
    scrubber, one surface a step taller. Its rows answer to the filter exactly as
    the pins do, and tapping one centres that pin and opens its popup.
  - **The list admits what the map cannot draw.** Anything in range with **no
    coordinates** is counted on a dashed row — *"3 in range have no location"* —
    which moves with the filter like everything else. They are in your filter and
    they are real; the map simply has nowhere to put them, and dropping them
    silently is how people stop trusting a filter.
  - **An empty result waits before it speaks.** Picking a range takes two taps,
    and the first often lands on an empty day — announcing "nothing in this
    range" between the taps reads as a refusal of something you're halfway
    through doing. The card appears once the range has been left alone for a
    moment. It disappears the instant the result stops being empty, always.
  - **Three kinds of nothing, told apart.** Nothing overlaps the selected days
    (the reader's doing — one tap undoes it, and the escape hatch brings hidden
    types back too) · nothing on the trip has a location yet · nothing has been
    added yet. The map stays visible underneath, dimmed: it is the screen's
    identity.
- **Events links to the map rather than carrying one.** It used to hold a
  List/Map toggle; the map is its own tab now, and one map is better than two. The
  link stays because "where is this?" is a question people ask while reading the
  itinerary.
- Any location with coordinates (events, stays, and both travel-plan legs) offers
  turn-by-turn **directions** to the coordinates in **Google Maps / Apple Maps /
  Waze** (`MapsHelper#directions_urls`). These surface two ways:
  - **Every location in the app is clickable** — itinerary cards, the travel
    tickets' legs, and map popups. Clicking opens a **modal**
    (`maps/directions_modal`) with a Leaflet map of the point and full-width
    "Open in …" buttons for each app. In the detail *sheet* the map is already
    on screen, so the same buttons sit inline beneath it and the location line is
    plain text.
  - **Leaflet marker popups** still render the links inline as compact
    **directions chips** (`maps/directions`). The icons are monochrome
    (`currentColor`, so they theme correctly): Google Maps & Waze from Simple
    Icons (CC0), Apple Maps a neutral map glyph.
  Free-typed places with no coordinates show neither.

## Chats, Friends & Inbox

Three screens, each answering one question. Chats and Friends were briefly merged
into one page called People; the merge answered "who am I talking to" and "who do
I know" with the same rows, and they turned out to be different questions.

**Chats** (`/chats`) — direct conversations, and nothing else. No roster.
- Starting one is the **＋ New** picker (`/chats/new`), which lists **friends**
  and **people on your trips** separately. That picker is why the split is safe:
  the original Messages page listed conversations with no way to begin one.
- A conversation with someone you have **not** added says so on the row, with the
  trip that connects you — a name you don't recognise is a name you don't trust.
  (You may message friends *and* trip companions — `User#can_dm_with?`.)
- Search covers names, codes **and message text**: you look for a conversation by
  what was said in it as often as by who said it.

**Friends** (`/friends`) — the roster, adding by code, and requests in flight.
- **One card** for codes (`.code-card`), two zones: theirs in on white, yours out
  on a tinted strip that bleeds to the card's edges. Two halves of one errand —
  you need theirs to send and yours to be found by — so they are never split
  across two cards. Stacked on a phone, side by side from `lg`. **Copy only**:
  the app has nowhere else to share a code to.
- **Waiting** holds both directions: received requests are answerable there, sent
  ones are informational — leaving them off the page made people ask twice.
- A row says **"never messaged"** when you haven't, which is the useful thing to
  know about a name here. Message / profile / remove sit behind a **⋯ menu**, and
  Message is the one crossing back to Chats.
- Search matches names and codes, once the roster passes five.

**Inbox** (`/inbox`) — everything waiting for an answer: trip invitations, friend
requests and mentions, as labelled groups in one scroll, no tabs. A group with
nothing in it isn't rendered. Opening the Inbox marks mentions read.

The top bar carries **Vacations · Chats** as words, then **Friends** and the
**Inbox** as icons on the right. Friends is an icon because it's somewhere you
visit occasionally (add someone, answer a request) while Chats is somewhere you
return to; it badges pending friend requests. Crossing between the two screens is
that bar, so neither page repeats it in-page.

Opening a trip's **channel hides the Chat panel's own heading** — the column is
the one place a spare line is worth having, and the chat's header now says where
you are: **trip › channel** ("Beach trip › General"), because "General" alone
doesn't say whose.

A **direct message has no breadcrumbs** — the thread's own header names who
you're talking to and carries the way back, so the crumbs repeated it and cost a
line of a screen that is mostly one long column. It runs wider than the old
`max-w-2xl` too: a DM is the whole page, not a card on it.

Old addresses redirect: `/people` and `/conversations` → `/chats`,
`/friendships` → `/friends`, `/notifications` → `/inbox`. Friend *mutations*
still POST/DELETE to `/friendships`; only navigation moved.

## Push notifications

- Opt-in per **device** (a browser grants permission; `PushSubscription` is one
  row per browser) and per **kind** on the **account** (four preferences, all
  defaulting on). Both are on Settings → Notifications, as two separate cards —
  conflating them is how someone turns something off on their phone and finds it
  still buzzing on their laptop.
- Four things are worth interrupting for, matching the notification bell:
  **@mentions** in a trip's chat, **direct messages**, **trip invitations** and
  **friend requests**. A trip's chat waits for a mention; a DM does not, because
  it was addressed to you by being sent at all.
- **Nothing is pushed to someone already looking at it.** The service worker
  checks for a visible window on the same path *and query string* before showing
  anything — a trip's chat and its map are the same pathname with a different
  `?tab=`.
- One buzz per conversation: pushes carry a `tag`, so a burst replaces itself
  rather than stacking.
- Delivery is fire-and-forget off the request (`PushNotificationJob`), and a
  failure never touches the thing it was reporting on. Endpoints that answer 404
  or 410 are deleted — a subscription dies when a browser is reinstalled or
  permission revoked, and retrying it forever is the alternative.
- **No third party and nothing to pay**: the push services belong to the browser
  vendors, and VAPID is a keypair the server generates for itself. With no keys
  configured the whole feature is a no-op, so development and the test suite are
  silent without stubbing.
- **Signing out hands the subscription back.** It belongs to the browser, not
  the session, so one left behind would deliver to whoever signs in next on that
  machine. Only that browser: signing out on a laptop does not silence a phone.
  The hand-back is raced against a timeout, because sign-out must never be
  blocked by a push service that won't answer.
- **On iOS there is no push at all unless the site is added to the Home Screen** —
  Safari delivers nothing to an ordinary tab. The settings page says so.

- **The map credit is folded behind an (i)** on *every* map that shows these
  tiles — the Map tab, the card and modal maps, and the location picker, which
  used to be built with `attributionControl: false` and carried none at all. The credit itself is
  required — OpenStreetMap's data is ODbL and MapTiler's terms ask for theirs —
  but a permanent bar across the map is not, and one tap brings it back.
  Leaflet's own "Leaflet" prefix is dropped: BSD-2 asks for credit as a courtesy,
  not as a condition.
- **A pin's popup is one shell for all four kinds** (`maps/_pin_popup`): a kind
  tile (emoji on a square tinted with the kind's colour), the **kind word** — the
  colour is reinforcement, never the message — a name of up to two lines, a
  **"when" line that is always present** (a time nobody set says "time not set",
  because a blank line reads as a fault), a facts row that isn't rendered when
  there is nothing (most things have no cost, no reactions, no photo), and two
  controls: **Directions**, which opens a *sheet* ("Directions to X") with the
  three apps on three named buttons — a 300px bubble is too small to choose in —
  and **Details**.
  - Facts by kind: a place counts its activities; an activity shows cost and
    reactions and says which place it is in; a stay shows nights, price and its
    photo if it has one; a leg names **whose it is** first, then the mode and
    service number — a pin at an airport means nothing until you know who is
    standing in it. A leg is titled by its *place*, not "Bob arrives".
  - **Several things at one address are listed, not picked between**: the bubble
    becomes a count and one row each.
  - The popup is rendered **server-side** and shipped in the marker payload —
    it is a card with four shapes, a menu and a photo, and building that in the
    browser means escaping by hand and re-implementing the app's wording.
- **A pin opens a sheet over the map, not a different tab.** Every marker's
  address is an overlay, and following one as a normal navigation lands on the
  trip page with *that* tab open — so tapping a place used to throw you out to
  Events. The popup links carry `data-turbo-frame="modal"`.
- **A travel pin opens that person's boarding pass** (`TravelPlansController#show`)
  rather than the Travel tab, which is a page about everyone. Reading a pass only
  needs you to be on the trip — `travel_editable?` governs writing, so a finished
  trip's pins still open.

## Expenses & finances

- Costs are **itemised as typed cost lines** (`CostLine`). Each line has an
  **amount**, an optional **label**, and a **category** from a builtin set —
  transport, food, drinks, lodging, tickets, shopping, misc (shown as "Other").
- A cost line hangs off an **event** (an activity or place) or the **vacation
  itself** (general costs not tied to any one item, e.g. travel insurance or
  gifts). A **stay** is never itemised — it keeps its own single price and counts
  as *lodging* in the breakdown.
- Events carry an inline **multi-line cost editor** (add/remove rows via the
  `cost-lines` Stimulus controller + nested attributes); a blank-amount row is
  dropped rather than saved.
- **General costs** — the vacation's own lines — are managed from their own card
  in the Finances panel, one line per overlay (`GeneralCostsController`). They are
  what the trip costs without belonging to anything on the itinerary: supplies
  bought before leaving, a group gift, insurance. They have no date and no
  location, which is the point of them.
  - **Anyone on the trip may add one** (`can_add_general_cost?`), tourists
    included — the person who paid for such a thing is as often a tourist as a
    guide, and unlike a suggested event there is no confirmation step, so a line
    counts the moment it is saved.
  - Each records **who added it** (`created_by`), shown on its row. Only that
    person, or a finance manager, may change or remove it
    (`can_edit_general_cost?`) — a shared list anyone can quietly rewrite is one
    nobody can trust. Lines that predate the column have no author and are a
    manager's to fix.
  - Adding one posts **no system message** in chat, deliberately — money edits
    (the budget target, a pledge) don't announce themselves either, and the
    Finances panel is where the group looks for them.
  - They follow `finances_editable?`, so they work in **preplan** (a dateless trip
    has no itinerary at all, which is exactly where these land) and stop when the
    trip is finished.
- **All money in the app is *planned/estimated*, not logged spending** — how the
  group actually settles up is left to them (spend tracking is out of scope).
- **Cost** (`Vacation#cost`) = the vacation's own cost lines + the cost lines of
  **confirmed** events + confirmed stays' totals. A tourist's pending suggestion
  never moves the numbers until it's approved; vacation-level lines always count.
  Costs are split **evenly** — `per_person_share` = cost ÷ (author + accepted
  members).
- The trip's money is framed as three numbers: **Cost** (what the plan costs,
  above), **Budget** (the optional target the author/guides set — the `budget`
  column), and **Funds** (what members have pledged). `over_budget?`/
  `budget_remaining` compare cost to the budget. **A zero budget counts as no
  target** (`budget_set?` requires a positive amount): nothing can be "over" it
  and it can't be an axis, so the budget and funding warnings, the sidebar meter
  and Home's money axis all treat it as unset rather than as a target of nothing.
- **Pledges** (`Pledge`, one per user) are what each member will put toward the
  trip — the shared pot. **Funds** (`funds`) is their sum. A pledge is a plain
  **amount in the trip's currency**, made and changed in an overlay opened from
  the Finances panel's funding card (adding and changing are the same upsert, and
  it can be removed from the same sheet). A pledge is a **positive** amount —
  promising nothing is what having no pledge already says, so zero is rejected
  rather than stored. A pledge is **never compared to any one person's share** —
  how the group actually splits costs is left to them (costs divide evenly). Any participant may pledge while finances are editable.
- **A pledge belongs to a participant** — as does a travel plan. When a membership
  goes — removed by the author, left, or an invitation declined — that member's
  pledge and travel plan on the trip go with it (`Membership` cleans both up on
  destroy, so every path is covered).
  Funds, the "pledged by N of M" count and the member rows therefore always
  describe the same set of people.
- **Anonymous pledges:** the author can turn on `anonymous_pledges` in the trip
  settings. When on, the per-member rows are hidden for everyone — only the group
  **Funds** total (and a count of how many pledged) shows, with a line saying
  amounts are hidden; you still see and edit your own pledge.
- The Finances panel is **one shared view** across preplan and planning (there is
  no separate "set up finances" page). It states the money picture in **three
  cards, each with one job**, and every edit happens in an **overlay**, never
  inline:
  1. **Planned cost** — the hero card: Cost as a display figure, the Budget
     target it is measured against, a progress bar, then what's left (or over)
     and the per-person share. Author/guides get an **Edit target** pill opening
     the budget overlay (`manages_finances?`, which unlike itinerary management
     isn't gated on the phase).
  2. **Funding** — Funds, how many of the participants have pledged, a
     Funds-toward-Budget bar (the success tone once fully funded), **your own
     pledge row** (the whole row opens the pledge overlay, and invites a pledge
     when you have none), then the other participants with their amount or "No
     pledge yet".
  3. **Where it goes** — the pure-CSS donut **grouped by category** (stays folded
     into lodging, a "Remaining" wedge while under budget) with the total in the
     hole and a two-column legend.
- Both overlays are the same component: a **display-size amount field** prefixed
  with the trip's currency symbol, **preset chips** that fill it in one tap (for
  the budget: the current plan cost and two round numbers above it; for a pledge:
  the fair share, what would cover the rest of the target, and matching the
  target — each dropped when it doesn't apply: the two target chips only exist to
  close a shortfall, so a funded trip offers neither, and no chip ever offers the
  amount the field already holds), a footnote saying what saving
  does, and a footer of Remove (pledges only) · Cancel · Save.
- Once finances are locked (`finances_editable?` — on course with
  `lock_finances_when_started`, or finished) the panel is **read-only**: the
  numbers still show, the edit affordances don't render at all. A tourist never
  sees the budget affordance, but may still pledge.
- The **only** phase difference is the cost breakdown: in **preplan** a dateless
  idea trip has no itinerary, so Cost is 0 — the "where it goes" card and the
  per-person share don't render, leaving the target, the pledges, and their bars.

## Arrivals & departures

- **You cannot leave before you got there.** With both legs a real journey, the
  departure must not fall before the arrival — same day is fine (people do arrive
  and leave in one day), same day *backwards* is not when both times are given.
  Checked on the server, and the departure picker takes the arrival as its floor.
  Only a floor: capping the *arrival* by a departure already typed makes the
  first field you fill refuse dates, which reads as a broken picker. The legs stay
  independent, so "already there, flying home on the 8th" has nothing to compare
  and remains legal.
- **Order: journeys first, soonest first; "already there" last.** The tab exists
  to say who to expect and when, so someone who lives there has nothing to expect
  and goes to the bottom — however early their empty `arrival_on` sorts in SQL,
  where NULLs lead and put exactly the wrong people at the top
  (`travel_plans_in_order`). Your own card is always first.
- An **Arrivals & departures** tab lets members share when (and optionally where) they arrive and
  head home. A **`TravelPlan`** (one per user per trip) holds an **arrival** and a
  **departure** leg. Each leg carries a **state**, and the two legs are
  independent — so "I already live there, but I fly home on the 8th" is an
  ordinary combination rather than a special case:
  - **Not decided yet** (`unset`) — nobody knows when to expect them. Covers both
    "hasn't answered" and "travelling, but hasn't said when": every surface asks
    the same question, and the answer is the same. The only state still nagged by
    the guidance list.
  - **Not travelling** (`not_travelling`) — answered, no journey. Shown as
    *"Already there"* on the arrival side, *"Not leaving"* on the departure, with
    an optional **note** saying why ("staying two extra weeks").
  - **Travelling** (`scheduled`) — a **day**, plus an optional **time**, an
    optional **mode**, an optional **reference**, and an optional **geocoded
    place** (same location autocomplete as events).
- **Mode** is how someone travels: plane, train, bus, ferry or car. It is
  **optional and never assumed** — no mode means no mode is shown, rather than
  the card claiming somebody flew. The **reference** is the flight or service
  number, and it is named by the mode: a driver is never asked for a flight
  number, and a car has no reference at all.
- A leg carries only data that fits it. Switching to "already there" clears that
  leg's day, time, place, coordinates, mode and reference; a note is cleared when
  the leg becomes a journey; a reference is cleared when the mode can't have one
  (or when no mode is given, since nothing can render a bare number). A day
  entered with no state given means *travelling*, and **an explicit "not
  travelling" beats a day already on the row** — otherwise the switch would
  appear to do nothing.
- **"Not travelling" is an answer, not silence.** The members rail, the guidance
  list, the boarding pass and the day counts all read the three states apart —
  someone who lives in the destination is never asked to share an arrival, and
  never reads as not having replied.
- Only the **owner** sets/edits/clears their own plan (`create` is an upsert on
  your own record). Editing follows `travel_editable?` — available planning
  onward (not preplan, which has no dates), until finished, and — if the trip
  locks travel on start — not while on course.
- The tab shows one card per member, one per row. **A card is a boarding pass
  only while at least one leg is a real journey** (avatar + name, Arrival — ✈ —
  Departure); with no journey on either leg the pass has nothing to carry and the
  card collapses to a **single row** — *"Here the whole time"*, *"Already there —
  hasn't said when they leave"*, or *"Hasn't shared travel yet"*.
- Within a pass, the three readings of a leg must not look alike: a **journey**
  (big date, mode-and-reference chip, place), an **answered "no journey"** (a
  solid accent panel, given the same weight as a date), and **silence** (a dashed,
  italic placeholder that holds the height of a date block so it sits level with a
  full leg opposite).
- Mode and reference ride in **one chip**, so an unfilled reference degrades to
  the mode word — *Flight*, *Train*, *Driving* — instead of an empty box. It only
  lights up in the accent colour once it carries something matchable. The owner
  additionally sees a dashed *"+ flight number"* invitation, named by the same
  mode vocabulary ("+ train number", "+ service"); nobody else sees any
  hint that something is missing.
- **Your own card is always present**, using a blank plan when you have no record
  — that row is what carries the call to action, so there's no separate prompt.
  Everyone else appears once they've answered something. Dates are **soft** — no
  range validation, no warnings.

## Chat

- Each vacation has a **Chat** tab listing its conversations, with the
  always-present **General** channel pinned on top, then **threads** below (each
  showing its creator). Any participant can create a thread (a titled topic
  channel); no new threads once the trip is finished.
- Opening a channel from the Chat tab renders it **in place, inside the trip
  shell** (sidebar, trip bar and member rail stay put) via a Turbo frame, with a
  **Threads** button to step back to the list. Opening a channel URL directly —
  and every direct message — still renders the standalone conversation page.
- A conversation **fills the trip page's main column**, top to bottom, so the
  composer sits at the foot of the screen and the page itself never scrolls.
  On a phone an open channel also **hides the bottom tab bar**, which would
  otherwise sit on the composer: a conversation gets the whole screen. The way
  out is the **Threads** button, or the trip bar at the top, which still goes
  Home — and the bar returns the moment either is used. The thread list keeps
  its tab bar; so does every other tab.
- Messages render as **chat bubbles**: yours sit right in the accent colour (no
  avatar or name — you know who you are), everyone else's sit left with their
  avatar and name; **system lines** are centred muted pills. Since a message is
  rendered once and broadcast to everyone (outside any request), "is this mine?"
  is decided **client-side** from a `current-user-id` meta tag.
- Consecutive messages from one person read as **one block**: the avatar and the
  name are shown once, at the top of it; the bubbles sit 3px apart with the
  corners facing the speaker's own edge squared off, and blocks are separated by
  air rather than a rule. A **system line** or a **day change** breaks the block,
  so alternating single messages never merge. Grouping is recomputed **in the
  browser** for the same reason "is this mine?" is — a live-broadcast message
  simply joins the block above it.
- **Timestamps are on demand**, not printed on every row. The time sits beside
  the bubble, in a slot that is always there: the block's closing message shows
  its own faintly, and asking for any other message's time — by hovering it, or
  tapping it on a phone — brings that one up. Nothing moves either way. The full
  date is always in the element's tooltip.
- A **day divider** — a small-caps "Today" / "Yesterday" / date between hairlines
  — opens the list above the oldest message shown and marks every calendar-day
  change after it, so every message on screen sits under a date. The relative
  wording is re-derived in the browser, so a page left open across midnight (or
  one that loads older messages after it) never mislabels a day.
- **Direct messages** are private 1:1 conversations on a separate **Messages**
  page (navbar icon). You can start one with a **friend** or **anyone you share
  a trip with** (buttons on the Friends page and a trip's member list); the same
  pair always reuses one conversation. A DM goes **read-only** if the two people
  are no longer friends *and* no longer share a trip. The inbox previews each
  conversation's last message (prefixed "You:" when you sent it).
- A **conversation** is real-time: messages posted by any participant appear live
  for everyone in the channel via Turbo Stream broadcasts (no reload), with the
  server as the source of truth.
- **Access is limited to the vacation's current participants** — the page only
  loads for a participant, and that's also what hands the client the signed
  stream name, so real-time delivery is gated too. Membership is derived from the
  vacation, so removed members lose access and new members see full history.
- The **General** channel is always open; **threads** become read-only once the
  trip is finished. Messages are plain text; editing/deleting are not in v1.
- **Activity log:** meaningful group actions are posted into the **General**
  channel as muted, avatar-less **system lines** ("Alice added the stay
  *$Seaside Villa*", "Bob approved the activity *#Snorkeling*", "Carol joined the
  trip", trip started/finished, trip dates changed, etc.) so the channel doubles
  as a lightweight record of what happened. They're deliberately quiet — no
  `@mention` parsing, no notifications, and **excluded from unread counts** — and
  are logged by a curated set of actions (adds/removals of places, activities and
  stays; suggestion approvals; lifecycle transitions and date changes;
  joins/leaves) via `SystemMessage.post`, not by blanket model callbacks.
- A log line whose subject **survives** the action it describes carries that
  subject as a **reference chip**, identical to a typed `#event` / `$stay`
  mention: it shows the item's *current* name (so a later rename is reflected)
  and opens its detail sheet. That covers adding, suggesting and approving a
  place, activity or stay. A **removal** line keeps the plain quoted name
  ("removed the stay “Gone flat”") — the item no longer exists, so a chip could
  only be broken. Nothing else links: lifecycle, membership, vision and
  date-proposal lines are plain, and a **person is never** the linked subject,
  because a user reference would send them a "mention" notification. A line whose
  subject is deleted afterwards degrades to the muted broken chip, which still
  names it.
- A channel loads only its most recent page of messages (never the whole
  history); a **"Load earlier messages"** control fetches older pages on demand.
- **Unread counts:** opening a conversation marks it read up to the latest
  message, and messages that arrive **while you're viewing** (tab visible,
  scrolled to the bottom) are marked read live too. Unread badges (others'
  messages you haven't seen) show per conversation in the vacation's Chat tab
  (and a total on the tab) and in the DM inbox. The navbar **Messages icon**
  carries a badge of your total unread direct messages. Your own messages never
  count.
- **Mentions & references:** typing a sigil opens an inline autocomplete —
  `@` for the conversation's **participants** (each suggestion shows the person's
  avatar and **friend code**), and in a vacation channel also `#` for the trip's
  **events** and `$` for its **stays** (DMs have no trip, so only `@` resolves).
  Picking a person inserts a self-delimiting, code-bearing token
  (`<@Name!12345>`) that resolves to that exact user, so two people who share a
  display name are never confused; a bare hand-typed `@Name` resolves only when
  it's unambiguous (otherwise it stays plain text — use the picker to choose).
  Posted mentions render as highlighted chips: an `@user` is a plain chip
  (hovering shows their friend code) that notifies the person, while a
  `#event`/`$stay` chip **opens that item's detail sheet** over the page you're
  on (they're only mentionable inside a trip's conversations, so the reader is
  always a participant). A reference whose target no longer exists shows as a
  **muted, unlinked chip carrying the name it was made against** — a snapshot
  taken when the message was posted, so a deleted stay, event or account is still
  named rather than reading "unknown". A *live* target always shows its own,
  current name, so a rename is reflected everywhere it is still referenced; the
  remembered name only ever surfaces after the target is gone (and a reference
  made before names were remembered still falls back to "unknown"). **A person is
  remembered by their `public_name`**, never their `display_name`: the snapshot
  outlives the account, and `display_name` falls back to the email for anyone
  without a nickname — which would republish an address the app never shows
  publicly. A marker with no reference row behind it is not a mention at all and
  renders as literal text, so a stay named `$[stay:12]` quoted into a removal
  line stays readable instead of erasing itself.

## Notifications

- The navbar **bell** and the notification centre gather what needs a user's
  attention across three tabs: **Invitations** (pending vacation invites),
  **Friend requests** (pending received), and **Mentions** (chat @mentions).
- Invitations and friend requests are derived live from their tables; **mentions**
  are stored `Notification` records. The bell count sums all three; opening the
  centre marks mentions as seen (clearing their part of the count).
- Each tab carries its own count badge: pending invitations, pending friend
  requests, and unread mentions (captured before the open clears them).

## Warnings

- A generic, reusable framework (`Warnings` base + per-subclass `check` DSL)
  surfaces non-blocking nudges, each tagged with a category.
- `VacationWarnings` currently checks:
  - **stays** — nights of the trip with no accommodation booked
    (`days_without_stay`).
  - **budget** — planned spending (Cost) over the Budget target.
  - **funding** — the group's pledges (Funds) fall short of the Budget target,
    or the plan already costs more than has been pledged (Cost over Funds).
  - **reactions** — the trip reads as negatively viewed: at least 65% of its
    event reactions are negative (only once there are ≥3 reactions, so a couple
    of grumpy votes can't trigger it). Every participant sees it — the whole
    group gets to know how the plan is landing.
  - **schedule** — activities that fall outside their place's range (only
    possible after the place's own dates or hours are narrowed).
  - **dates** — events or stays that fall outside the **trip's** dates (only
    possible after the trip's range is narrowed; creation is blocked otherwise).
- Warnings show as an amber button (with a count) on the trip header that opens
  a modal listing them grouped by category. Add a new nudge by adding one
  `check` block.

## Notifications

- A **notification centre** (bell in the navbar, with a pending count badge)
  gathers things needing the user's attention, split into tabs:
  - **Invitations** — pending vacation invitations (accept / decline).
  - **Friend requests** — pending received requests (accept / reject).
- The vacations index shows a light alert linking here when invitations are
  pending. Acting on an item keeps the user where they acted (`redirect_back`).

## Theming

- Users pick from several themes: light, dark, sakura, dark_sakura, tropical,
  deep_sea, sunset — each a full background (gradients/blurs), not just a colour
  scheme.
- Themes are defined as CSS custom-property tokens under `[data-theme]` on both
  `<html>` (no-flash / colour-scheme) and `<body>` (Turbo re-renders the body).
  Components use semantic classes (`.app-surface`, `.btn*`, `.app-field`, etc.).
  Every theme defines the same token set, including **`--success`** and
  **`--warning`** (used by the budget bars, the preplan readiness ticks and the
  warning glyphs) — views never hardcode a colour. The only deliberately
  theme-neutral values are the hero chrome (light text over photography) and the
  **`--kind-place` / `--kind-activity` / `--kind-stay`** map colours, which must
  match the Leaflet pins (see `MapsHelper`).
- The theme is chosen on the settings page and previews live.
- The same page carries **Trip tips** — one switch turning the "What you can do"
  block on a trip's Home page on or off across every trip (see *Vacations*).
- **Signed-out pages** (home, login, signup) carry no `[data-theme]` and instead
  follow the browser's `prefers-color-scheme`: the dark palette is applied
  automatically when the visitor's OS prefers dark, otherwise light. A signed-in
  user's saved choice always wins (an explicit `[data-theme]` is present), so
  picking "light" is respected even under an OS dark setting.
- **New accounts inherit that preference as their saved theme:** the sign-up form
  submits the visitor's current `prefers-color-scheme` (a hidden field filled by
  JS), so a dark-mode browser creates an account already set to the dark theme
  rather than light. The value is validated against the theme list; without JS
  the default is light. Users can change it later on the settings page.

## A trip updates itself while you're looking at it

Several people plan a trip at the same time, so the page cannot be a snapshot of
the moment it loaded. Whenever anything on a trip changes — an event, a place, a
stay, a travel plan, a cost, a reaction, a pledge, a vision, a date proposal, a
vote, a membership, the trip's own name or dates, or a message in one of its
chats — everyone looking at that trip is told, and their page catches up on its
own. Nothing has to be reloaded, and nothing appears or vanishes only because you
happened to edit something else.

What is broadcast is a *signal*, not content: each browser re-fetches **its own**
page and morphs the result in. That matters because no two people see the same
trip — an author, a guide and a tourist get different buttons, your own rows read
differently from someone else's, and the suggestion filter is per reader. So
everyone updates to their own view, keeps their open tab (it lives in the URL),
and keeps their scroll position.

Three things it deliberately does **not** disturb:

- **A form you are filling in.** An update that arrives while a modal or sheet is
  open is held, and applied when you close it. Several held updates collapse into
  one.
- **A tab nobody is looking at.** A trip left open in the background stops
  re-rendering, and catches up the moment you return to it — you would only ever
  have seen the last of those updates anyway.
- **The map.** Its pins change; the map itself is never re-created, so it keeps
  your zoom and position and re-fetches no tiles.
- **Your own edits.** Saving something yourself renders once, not twice.

Chat is the exception, and deliberately so. A message updates the **unread
badges** — the Chat tab's total and each conversation's row — and nothing else: a
busy conversation must not re-render a page for everyone on every line. Those
badges are per reader (your unread count is not mine, and it is zero for whoever
wrote the message), and marking a conversation read returns yours corrected, so
the count for the thread you are actually reading never lingers.

Bursts collapse. Ten changes in a few seconds are one immediate update and one
catch-up at the end, rather than ten — and the catch-up always carries the last
state, so nothing is left showing the second-to-last.

Direct messages between friends update the chat itself, but touch no trip.
Badges *outside* a trip page (the navbar's chat count) still wait for a
navigation.

## UI & interaction conventions

- **Hotwire-first:** Turbo Drive for navigation, small Stimulus controllers for
  interactivity (tabs, dialogs/modals, dropdown menu, emoji picker, list filter,
  suggestions), and Turbo Streams for in-place updates (e.g. event reactions).
  No front-end framework.
- Inline SVG icons via the `icon(name)` helper; the trip page's open tab is a
  `?tab=` parameter (a `#fragment` still deep-links, client-side).

### Image uploads

- Every image upload (avatars, vacation banners, stay photos) goes through a
  shared **client-side cropper** (Cropper.js, vendored) before the file leaves the
  browser. Picking a file opens a modal locked to the upload's required aspect
  ratio — 1:1 for avatars, 3:1 for vacation banners, 3.5:1 for a stay's cover
  banner — or **free-form** when no ratio is required (a stay's extra photos keep
  whatever shape you crop). The confirmed crop is **downscaled to a per-upload
  pixel cap and re-encoded as WebP** (so the stored original is already
  right-sized; there is no separate variant or thumbnail system). Multi-photo
  uploads (a stay's extra photos) crop each selected photo in sequence, and
  **accumulate**: you can add photos one at a time across several browses — each
  new pick is appended rather than replacing what you already chose.
- After cropping, a **thumbnail preview** of what will be uploaded is shown next
  to the field; for single-image uploads (avatar, banner) the existing picture is
  hidden once a new crop is chosen, so only the pending image is shown. In
  multi-photo uploads each pending thumbnail has a **red ✕ badge** to drop it
  before saving. On the stay form, the already-saved photos are shown as a
  separate grid where each likewise has a ✕ badge to mark it for removal on save.
- The cropper is UX only; the real guard is server-side. The `ImageValidatable`
  concern (`validates_image`) rejects any attachment that isn't a PNG/JPEG/WebP/GIF
  or exceeds the size cap, so a request that bypasses the browser still can't store
  an unsupported or oversized file.
