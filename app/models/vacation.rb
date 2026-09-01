# A trip planned by its +author+, joined by member users (via accepted
# memberships), and filled with events. Members hold a role (tourist/guide);
# the author outranks everyone. See #role_of and the permission predicates.
class Vacation < ApplicationRecord
  include BroadcastsTripRefresh
  belongs_to :author, class_name: "User"

  has_many :memberships, dependent: :destroy
  has_many :accepted_memberships, -> { accepted }, class_name: "Membership", inverse_of: :vacation
  has_many :members, through: :accepted_memberships, source: :user
  has_many :events, dependent: :destroy
  has_many :stays, dependent: :destroy
  # General cost lines not tied to any one event (e.g. travel insurance, gifts).
  has_many :cost_lines, as: :costable, dependent: :destroy
  # What each member pledges toward the trip (the shared pot); one per user.
  has_many :pledges, dependent: :destroy
  # Members' arrival/departure plans; one per user.
  has_many :travel_plans, dependent: :destroy
  has_many :conversations, dependent: :destroy
  # Preplan proposals: candidate date ranges and trip "visions" the group votes on.
  has_many :date_proposals, dependent: :destroy
  has_many :visions, dependent: :destroy

  include ImageValidatable
  has_one_attached :banner_photo
  validates_image :banner_photo

  # Lifecycle state. Transitions are author-driven and manual (see the guards
  # below); dates only gate whether a transition is allowed, never trigger it.
  # +preplan+ comes before planning: a dateless "idea" stage where the group
  # votes on dates and a vision before committing (see VACATION_LIFECYCLE.md).
  enum :status, { planning: 0, on_course: 1, finished: 2, preplan: 3 }

  # Trip setting: who may send invitations (see #can_add_members?). Prefixed to
  # keep the generated predicates clear of the role helpers (author?, etc.).
  enum :invite_policy, { author_only: 0, guides: 1, everyone: 2 }, prefix: :invite

  validates :name, presence: true
  validates :start_date, presence: true, unless: :preplan? # decided during preplan
  validates :budget, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :currency, inclusion: { in: Currency::SUPPORTED.keys }
  validate :end_date_after_start_date

  # ---- Lifecycle ---------------------------------------------------------
  # Transitions are always available in the right state — the author may start or
  # finish whenever (e.g. leaving a day early, or coming home sooner than
  # planned). The dates don't gate the transition; they only decide how
  # insistently we prompt for it (see #start_due? / #finish_due?).

  # Preplan -> Planning. The trip leaves the idea stage once the author has locked
  # in the winning date range and vision (which set start_date/end_date and the
  # description), so both must be present.
  def can_begin_planning?
    preplan? && start_date.present? && description.present?
  end

  # Planning -> On course.
  def can_start?
    planning?
  end

  # On course -> Finished.
  def can_finish?
    on_course?
  end

  # The start date has arrived (or passed) but the trip is still in planning —
  # time to nudge the author to begin.
  def start_due?
    planning? && start_date.present? && Date.current >= start_date
  end

  # The end date has passed but the trip is still on course — time to nudge the
  # author to wrap up. Open-ended trips are never "due" this way.
  def finish_due?
    on_course? && end_date.present? && Date.current > end_date
  end

  # On course -> Planning. The author can always step back to planning.
  def can_revert_to_planning?
    on_course?
  end

  # Finished -> On course. A finished trip's dates are locked; reopening it is how
  # the author makes further changes.
  def can_reopen?
    finished?
  end

  # Content (events, stays, cost lines) can only be changed before the trip is
  # finished.
  def editable?
    !finished?
  end

  # Whether the itinerary (events & stays) can currently be edited: never once
  # finished, and — if the trip is set to lock its itinerary on start — not while
  # on course either. (Trip setting: lock_itinerary_when_started.)
  def itinerary_editable?
    editable? && !(on_course? && lock_itinerary_when_started?)
  end

  # Same idea for the money side (budget & pledges), gated by
  # lock_finances_when_started.
  def finances_editable?
    editable? && !(on_course? && lock_finances_when_started?)
  end

  # Members set their arrival/departure once the trip has dates (planning
  # onward), until it's finished — and, if the trip locks travel on start, not
  # while on course. (Trip setting: lock_travel_when_started.)
  def travel_editable?
    editable? && !preplan? && !(on_course? && lock_travel_when_started?)
  end

  # Calendar days the trip spans. Uses end_date when present; otherwise falls
  # back to the span of scheduled events (nil when open-ended with no events).
  def length_in_days
    return nil if start_date.nil? # dateless preplan trip

    finish = end_date || events.filter_map { |e| (e.ends_at || e.starts_at)&.to_date }.max
    return nil if finish.nil?

    (finish - start_date).to_i + 1
  end

  # Days the trip has actually covered — for "time spent together" stats: the
  # full span once finished, up to today while on course, and none while still
  # planning (you haven't spent that time yet). Inclusive day count.
  def days_spent(today = Date.current)
    return 0 if planning? || start_date.nil?

    finish = finished? ? (end_date || today) : today
    [ (finish - start_date).to_i + 1, 0 ].max
  end

  # ---- Finances ----------------------------------------------------------
  # A zero target is no target: nothing can be "over" it, it can't be an axis,
  # and treating it as set made Home say "no target set" while the warnings said
  # the plan was over budget — on the same screen.
  def budget_set?
    budget.present? && budget.positive?
  end

  def stays_total
    stays.select(&:confirmed?).sum(&:total_cost)
  end

  # Cost lines that count toward the plan's Cost: the vacation's own general
  # lines, plus those on *confirmed* events. A tourist's unapproved suggestion
  # shouldn't move the budget, so its lines are excluded until it's confirmed.
  #
  # Memoized: a trip page asks for the trip's Cost about nine times (the header,
  # the budget bar, the warnings, the Finances panel), and each ask was querying
  # every event and every cost line again. Cleared by #reload, which is what
  # anything holding a stale trip should be calling anyway.
  def counted_cost_lines
    @counted_cost_lines ||=
      cost_lines.to_a + events.includes(:cost_lines).select(&:confirmed?).flat_map(&:cost_lines)
  end

  def reload(...)
    @counted_cost_lines = nil
    super
  end

  def cost_lines_total
    counted_cost_lines.sum { |line| line.amount || 0 }
  end

  # Cost: everything planned to be spent — itemised cost lines plus confirmed
  # stays (which count as lodging).
  def cost
    cost_lines_total + stays_total
  end

  def over_budget?
    budget_set? && cost > budget
  end

  def budget_remaining
    return nil unless budget_set?

    budget - cost
  end

  # Planned spend divided across the author + accepted members.
  def per_person_share
    people = member_ids.size + 1
    (cost / people).round(2)
  end

  # Funds: the money members have pledged toward the trip (the shared pot).
  def funds
    pledges.sum(:amount)
  end

  # The group's pledges don't yet reach the budget target. Only meaningful once a
  # budget is set and someone has actually pledged.
  def underfunded?
    budget_set? && pledges.any? && funds < budget
  end

  # The plan already costs more than the group has pledged to cover.
  def cost_over_funds?
    funds.positive? && cost > funds
  end

  # Trip nights (check-out day excluded) not covered by any stay. Empty when the
  # vacation is open-ended (no end_date) or fully covered.
  def days_without_stay
    return [] if start_date.blank? || end_date.blank?

    covered = stays.select(&:confirmed?).flat_map { |stay| (stay.start_date...stay.end_date).to_a }.to_set
    (start_date...end_date).reject { |night| covered.include?(night) }
  end

  # Everyone who can see the vacation: the author plus accepted members.
  def participants
    User.where(id: [ author_id, *member_ids ]).distinct
  end

  # Same set as +participants+, but built from the already-loaded associations so
  # a list of vacations can render member avatars without a query per row (the
  # index preloads :author and memberships: :user).
  def participant_list
    ([ author ] + memberships.select(&:accepted?).map(&:user)).compact.uniq
  end

  # The always-present General channel, created on first use.
  def general_conversation
    conversations.find_or_create_by!(kind: :general)
  end

  # Topic threads, newest first.
  def threads
    conversations.thread.order(created_at: :desc)
  end

  # The role +user+ holds here: :author, :guide, :tourist, or nil (outsider /
  # only invited). Only accepted memberships count.
  # Memoised per instance: every permission predicate goes through this, and a
  # single page render asks several of them about the same person — so without
  # it a non-author pays one query per question. An instance lives for one
  # request, so it can't go stale.
  def role_of(user)
    return nil if user.nil?
    return :author if author_id == user.id

    @role_of ||= {}
    return @role_of[user.id] if @role_of.key?(user.id)

    @role_of[user.id] = accepted_memberships.find_by(user_id: user.id)&.role&.to_sym
  end

  def author?(user)
    user.present? && author_id == user.id
  end

  # Author or an accepted member of any role can view the vacation.
  def participant?(user)
    role_of(user).present?
  end

  # Author and guides may create/edit/remove events — but not once the trip is
  # finished (everything becomes read-only then).
  def manages_events?(user)
    itinerary_editable? && !preplan? && %i[author guide].include?(role_of(user))
  end

  # Author and guides may set the budget target. Unlike itinerary content this is
  # allowed in **preplan** too (a target can be agreed before dates are locked).
  def manages_finances?(user)
    finances_editable? && %i[author guide].include?(role_of(user))
  end

  # General costs — the trip's own cost lines — are open to *everyone* on the
  # trip, not just author and guides. They are the money that belongs to the trip
  # without belonging to any one thing on it (supplies bought at home, a group
  # gift), and the person who paid for such a thing is as often a tourist as a
  # guide. Unlike a suggested event there is no confirmation step, so a line
  # counts the moment it is saved — which is why each one records who added it.
  def can_add_general_cost?(user)
    finances_editable? && participant?(user)
  end

  # Yours to change, or a manager's. Anyone may *add* to the shared list, but a
  # shared list where anyone can quietly rewrite anyone else's number is one
  # nobody can trust.
  def can_edit_general_cost?(user, line)
    return false unless finances_editable? && participant?(user)

    line.created_by_id == user&.id || manages_finances?(user)
  end

  # Any participant may contribute itinerary content while it's editable. A
  # manager's addition is confirmed outright; anyone else's comes in as a
  # suggestion — but only if the trip allows suggestions (setting).
  def can_add_content?(user)
    return false unless itinerary_editable? && !preplan? && participant?(user)

    manages_events?(user) || allow_suggestions?
  end

  # Author and guides may invite plain members (tourists). Only the author may
  # invite guides — enforced in the controller by the requested role. No new
  # invitations once the trip is finished.
  # Who may send invitations, per the trip's invite_policy setting (inviting
  # someone *as a guide* additionally needs #can_appoint_guides?).
  def can_add_members?(user)
    return false unless editable?

    case invite_policy
    when "author_only" then author?(user)
    when "guides" then %i[author guide].include?(role_of(user))
    when "everyone" then participant?(user)
    end
  end

  # Who may drive lifecycle transitions (start/finish/revert/reopen): the author
  # always, and guides when guides_manage_lifecycle is on. Locking-in preplan
  # dates/vision (begin_planning) and deleting the trip stay author-only.
  def can_manage_lifecycle?(user)
    author?(user) || (role_of(user) == :guide && guides_manage_lifecycle?)
  end

  # Who may make someone a guide — promote a member, or invite directly as a
  # guide: the author always, and guides when guides_appoint_guides is on.
  def can_appoint_guides?(user)
    author?(user) || (role_of(user) == :guide && guides_appoint_guides?)
  end

  # Editing the vacation, deleting it, inviting guides, and changing roles are
  # the author's alone.
  def can_administer?(user)
    author?(user)
  end


  private

  # The trip *is* the trip: its name, dates and phase are on every tab. A trip
  # that has just been deleted tells nobody: a refresh would send everyone
  # reading it to fetch a page that no longer exists.
  def broadcast_trip = destroyed? ? nil : self

  def end_date_after_start_date
    return if end_date.blank? || start_date.blank?

    errors.add(:end_date, "must be on or after the start date") if end_date < start_date
  end
end
