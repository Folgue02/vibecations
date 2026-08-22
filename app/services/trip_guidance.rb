# "What you can do" — the teaching block on trip Home.
#
# This is **not** diagnostics. VacationWarnings says what's wrong with the
# *trip* and clears when the data changes; this says what *this person* hasn't
# tried yet, and clears when they do it. Different lifecycle, different card.
#
# The rule for every item is **capability × novelty**: it appears only if this
# reader may do it (their role, the trip's phase and the trip's settings all
# allow it) *and* they haven't done it yet. That is what stops the block
# becoming wallpaper — it empties itself as somebody learns the app.
#
# **Roles are partitioned, not stacked.** An organiser (author or guide) is
# offered the things only an organiser can do; everyone else the things a member
# does. Neither list is a superset of the other, and neither is ever longer than
# MAX_ITEMS rows.
#
# It reads everything from the TripHome it's handed — the same already-loaded
# collections every other Home widget uses — so novelty costs no queries at all.
# The one exception is *capability*: permission questions belong on Vacation
# (see CODE_MAP), and Vacation#role_of asks the database for anyone who isn't
# the author. Capabilities asked here are memoised, TripHome#approver? is
# memoised (the Suggestions card asks it too), and Vacation#role_of memoises per
# instance — so a render costs **zero queries for the author and one for anyone
# else**, whatever the phase. It is O(1) in the size of the trip, which is what
# the scaling test pins. (The invite item can add a second, but only for someone
# who would otherwise be shown it.)
#
# Two things the design proposed that the models forbid, and that are therefore
# deliberately absent (see docs/history/TRIP_HOME_PLAN.md):
#
#   * **Reacting to a finished trip.** Event#reactable? / Stay#reactable? are
#     false once a trip is finished.
#   * **"Add your photos from the trip"** in the finished phase. Photos hang off
#     a Stay, and Stay#editable_by? runs through Vacation#manages_events? →
#     #itinerary_editable? → #editable?, which is false once the trip is
#     finished. Nobody may add a photo to a finished trip, so nobody is told to.
#     The finished phase consequently has no items and always reads "You're all
#     set." — which is a fair thing to say about a trip that is over.
class TripGuidance
  # Never more than three rows. The lists below are written three long, but the
  # cap is enforced rather than assumed.
  MAX_ITEMS = 3

  # One row: a verb-first title, one line of why it matters to the group, the
  # tab where the thing is actually done, and an optional count badge.
  #
  # `mobile_only` is the members panel's problem, not a style choice: that panel
  # is `lg:hidden` (desktop shows the rail instead) and tabs_controller heals a
  # link naming it straight back to Home, so on a wide screen the row can't be a
  # link. It still *renders* there — hiding it outright would mean a desktop
  # reader is never told the thing at all, and the block's content would differ
  # by viewport width, which nothing else on Home does. Above `lg` it loses the
  # link and gains a hint naming the control in the rail (see #desktop_hint).
  Item = Struct.new(:key, :title, :body, :tab, :icon, :count, :mobile_only, keyword_init: true) do
    # What a row says instead of linking, on a width where its tab can't render.
    # Teaching where the control is beats saying nothing at all.
    def desktop_hint
      mobile_only ? " Use + Add in the members list." : ""
    end
  end

  def initialize(home)
    @home = home
    @asked = {}
  end

  attr_reader :home

  delegate :vacation, :user, :events, :stays, :travel_plans, :date_proposals,
           :visions, :memberships, to: :home

  # Hidden on every trip this person is on, and restorable from Settings.
  def dismissed?
    user.present? && user.hide_trip_tips?
  end

  # The rows, capped. Computed whether or not tips are dismissed: the dismissed
  # line only has something to say when it is actually hiding something.
  def items
    @items ||= candidates.compact.first(MAX_ITEMS)
  end

  def any?
    items.any?
  end

  # True when every row we'd show is one the desktop can't act on — the view

  private

  # Author and guides are offered the organiser's verbs; every other
  # participant the member's. An outsider is offered nothing (they can't see
  # the page anyway).
  def organiser?
    %i[author guide].include?(home.role_of(user))
  end

  def candidates
    return [] if user.nil? || home.role_of(user).nil?

    if vacation.preplan?
      organiser? ? [ invite, lock_dates, write_vision ] : [ propose_dates, vote_on_vision, say_hello ]
    elsif vacation.planning?
      organiser? ? [ set_budget, review_suggestions, invite ] : [ suggest_stay, react, share_travel ]
    elsif vacation.on_course?
      organiser? ? [ review_suggestions, set_budget ] : [ share_travel, react ]
    else
      [] # finished — see the class comment
    end
  end

  # ---- Preplan, as a member ---------------------------------------------

  def propose_dates
    return nil if date_proposals.any? { |p| p.proposed_by_id == user.id }

    Item.new(key: :propose_dates, tab: "dates", icon: :calendar,
             title: "Propose dates that work for you",
             body: "Everyone puts one date range forward and the group votes. " \
                   "The trip can only land on a week that suits you if you say which week that is.")
  end

  def vote_on_vision
    # Nothing to vote on isn't a thing you've failed to do: a field nobody has
    # proposed anything for isn't a question yet.
    return nil if visions.empty?
    return nil if voted?(visions)

    Item.new(key: :vote_on_vision, tab: "vision", icon: :flag,
             title: "Vote on the vision",
             body: "One vote each decides what this trip is actually for. Until yours is in, " \
                   "whoever is ahead is ahead without you.")
  end

  def say_hello
    return nil if home.posted_in_chat?

    Item.new(key: :say_hello, tab: "chat", icon: :chat,
             title: "Say hello in the group chat",
             body: "It's where the trip gets argued out. Nothing here is decided by the app — " \
                   "it's decided by whoever is talking.")
  end

  # ---- Preplan, as an organiser -----------------------------------------

  def lock_dates
    # Author-only, and only once it's genuinely closable: everyone has voted,
    # so picking a winner isn't overruling anybody.
    return nil unless asked(:author) { vacation.author?(user) }
    return nil if vacation.start_date.present?
    return nil if date_proposals.empty? || home.awaiting_dates.any?

    Item.new(key: :lock_dates, tab: "dates", icon: :calendar,
             title: "Lock in the dates",
             body: "Everyone has voted and only you can close it. Picking the winning range " \
                   "gives the trip its dates and lets planning start.")
  end

  def write_vision
    return nil if visions.any?

    Item.new(key: :write_vision, tab: "vision", icon: :flag,
             title: "Write the vision yourself",
             body: "Nobody has said what this trip is for yet. A line or two gives the group " \
                   "something to vote on instead of a blank field.")
  end

  # ---- Members ----------------------------------------------------------

  def suggest_stay
    return nil unless asked(:add_content) { vacation.can_add_content?(user) }
    return nil if stays.any? { |stay| stay.created_by_id == user.id }
    # Possible but pointless: every night already has somewhere to sleep.
    return nil if home.coverage_known? && home.uncovered_nights.empty?

    Item.new(key: :suggest_stay, tab: "stays", icon: :home,
             count: (home.uncovered_nights.size if home.coverage_known?),
             title: "Suggest a place to stay",
             body: "Anyone can put a place forward — the guides decide. A night with nowhere " \
                   "booked is the group's biggest gap.")
  end

  def react
    return nil unless home.reactions?          # the trip switched them off
    return nil if vacation.finished?           # Event#reactable? is false by then
    return nil unless reactable_items?         # nothing to react to yet
    return nil if reacted?

    Item.new(key: :react, tab: "events", icon: :bolt,
             title: "React to the activities",
             body: "A tap is how the group finds out which plans people are actually excited " \
                   "about, without anyone having to ask.")
  end

  def share_travel
    return nil unless asked(:travel) { vacation.travel_editable? }
    # #answered?, not #arrival?: "I'm already there" is an answer, and someone who
    # gave it must not keep being asked to give one.
    return nil if travel_plans.any? { |plan| plan.user_id == user.id && plan.answered? }

    Item.new(key: :share_travel, tab: "travel", icon: :plane,
             title: "Share your arrival",
             body: "Once the group knows when you land, the first day can be planned around it " \
                   "— and nobody has to chase you for it.")
  end

  # ---- Organisers -------------------------------------------------------

  def set_budget
    return nil unless asked(:finances) { vacation.manages_finances?(user) }
    return nil if home.target?

    Item.new(key: :set_budget, tab: "finances", icon: :money,
             title: "Set a budget target",
             body: "A target turns the running cost into something the group can judge. " \
                   "Without one there's a number and nothing to measure it against.")
  end

  def review_suggestions
    return nil unless home.approver?
    return nil unless home.suggestions?

    Item.new(key: :review_suggestions, tab: home.suggestions_tab, icon: :check,
             count: home.suggestions.size,
             title: "Review the suggestions waiting on you",
             body: "Nothing anyone suggested counts towards the plan until you approve it.")
  end

  def invite
    return nil unless asked(:add_members) { vacation.can_add_members?(user) }
    # They've invited nobody: it's still just them, and no invitation is out.
    return nil unless home.participant_count <= 1 && home.pending_invitations.empty?
    # And there is somebody to invite. Invitations only go to friends, so a
    # person with none would get a row that no action of theirs can clear —
    # exactly the wallpaper capability × novelty exists to prevent. One query,
    # and only for someone who is otherwise about to be shown the row.
    return nil unless asked(:has_friends) { user&.friends&.exists? }

    Item.new(key: :invite, tab: "members", icon: :users, mobile_only: true,
             title: "Invite the rest of the group",
             body: "It's only you so far. Invitations go to people you're friends with, " \
                   "and stay pending until they accept.")
  end

  # ---- Novelty, derived from the loaded collections ----------------------

  def voted?(proposals)
    proposals.any? { |proposal| proposal.votes.any? { |vote| vote.user_id == user.id } }
  end

  def reacted?
    (events + stays).any? { |item| item.reactions.any? { |reaction| reaction.user_id == user.id } }
  end

  # Is there anything this reader could actually react to? Mirrors
  # Event#reactable?'s timing rule off the loaded events rather than calling it
  # per event, which would re-ask Vacation#participant? every time: while
  # planning, any confirmed activity; on course, only ones that haven't started.
  def reactable_items?
    events.any? do |event|
      next false unless event.confirmed? && event.activity?

      vacation.planning? || event.starts_at.blank? || event.starts_at > home.now
    end
  end

  # Permission questions go to Vacation, which is the authority — but
  # Vacation#role_of queries for anyone who isn't the author, so each distinct
  # question is asked at most once per render.
  def asked(key)
    return @asked[key] if @asked.key?(key)

    @asked[key] = yield
  end
end
