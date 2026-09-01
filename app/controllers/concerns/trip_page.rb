# Lets a controller other than VacationsController answer with the trip page
# itself instead of a standalone page.
#
# `render_overlay` is the one every trip-scoped detail/form action uses: a
# click-through (a Turbo frame request) gets just the dialog, direct navigation
# gets the trip page with that dialog already open — no redirect, no query
# param, no extra request. `load_trip_page` is the half that fills in every ivar
# vacations/show reads.
#
# The preplan branch loads nothing itinerary-shaped, exactly as vacations#show
# did: a trip that hasn't been dated yet has no events, stays or travel plans.
# Either way it ends by building @trip_home (see TripHome), the single object
# the Home panel's widgets read from.
module TripPage
  extend ActiveSupport::Concern

  # The panels vacations/show renders, by phase. The open panel is chosen
  # server-side from ?tab= (see #trip_tab_param) — a fragment never reaches the
  # server, so it cannot survive the redirect that follows a write.
  #
  # Phase matters: a preplan trip has no events panel at all, so ?tab=events
  # there must fall back to Home rather than ship a page with nothing visible.
  # There is no phase-only panel any more: the on-course `now` timeline and the
  # finished `summary` grid were absorbed by Home's per-phase cards, so an old
  # ?tab=now / ?tab=summary link falls back to Home, which is where their
  # content went.
  # `members` is mobile-only markup (the desktop rail shows the same roster), so
  # nothing ever *redirects* to it — see MembershipsController.
  COMMON_TABS = %w[home finances chat members].freeze
  PREPLAN_TABS = %w[dates vision].freeze
  PLANNED_TABS = %w[events stays travel map].freeze

  private

  # Answers with +modal+ (a spec — see shared/_modal_slot) as an overlay.
  # Requires @vacation to be set. The dialog must be driven by the @modal ivar:
  # with `render template:`, a content_for set in the rendered template is
  # silently dropped (see UI_PATTERNS gotchas).
  def render_overlay(modal, status: :ok)
    @modal = modal
    return render "shared/overlay", status: status if turbo_frame_request?

    # canonical_path: the page under the dialog is the trip, so the address bar
    # is corrected to match it — otherwise Turbo's post-save refresh re-fetches
    # this URL and the overlay springs straight back open.
    #
    # The tab matters: the trip page picks its panel from ?tab=, so a deep link
    # that dropped it would land you on Home (the default) after saving. Every
    # modal spec therefore carries a `tab:`.
    @modal = modal.merge(canonical_path: vacation_path(@vacation, tab: modal[:tab]))
    load_trip_page(@vacation)
    @active_tab = modal[:tab] if modal[:tab].present?
    render template: "vacations/show", status: status
  end

  # The panel the page opens on. Home is the landing tab, so anything the
  # request doesn't name — or names for a phase this trip isn't in — falls back
  # to it.
  def trip_tab_param
    trip_tabs_for(@vacation).include?(params[:tab]) ? params[:tab] : "home"
  end

  def trip_tabs_for(vacation)
    COMMON_TABS + (vacation.preplan? ? PREPLAN_TABS : PLANNED_TABS)
  end

  def load_trip_page(vacation)
    @vacation = vacation
    @active_tab = trip_tab_param
    @general_conversation = @vacation.general_conversation
    @threads = @vacation.threads.includes(:created_by)
    @chat_unread = ConversationRead.unread_counts(current_user, [ @general_conversation.id, *@threads.map(&:id) ])
    @warnings = VacationWarnings.new(@vacation)
    @pledges = @vacation.pledges.includes(user: { avatar_attachment: :blob })
    # The roster, loaded once: Home's Members / Who came cards and TripHome's
    # "who hasn't voted yet" all need it, and Vacation#participants queries on
    # every call.
    @memberships = @vacation.memberships.includes(user: { avatar_attachment: :blob }).to_a
    # .compact.uniq for the same reason Vacation#participant_list has it: an author
    # who also held an accepted membership row would otherwise be counted twice.
    @participants = ([ @vacation.author ] + @memberships.select(&:accepted?).map(&:user)).compact.uniq

    if @vacation.preplan?
      @date_proposals = @vacation.date_proposals.includes(:proposed_by, votes: :user).order(:start_date)
      @visions = @vacation.visions.includes(:proposed_by, votes: :user).order(:created_at)
      # Guidance's one fact that isn't in a collection we already hold: whether
      # this reader has ever said anything in the trip's chat. One `exists?`, and
      # only here — preplan is the only phase whose guidance asks it. Everything
      # else TripGuidance needs is derived from the arrays above.
      #
      # It is NOT skipped for someone who has hidden tips: faking it as "done"
      # also removes that item from the list, and the dismissed line is supposed
      # to appear only while tips are actually hiding something — so the reader
      # lost both the item and the one route back to Settings.
      @chat_posted = @general_conversation.messages.where(user_id: current_user&.id, system: false).exists?
    else
      # `created_by` and its avatar are in here because every card ends with
      # "Added by <avatar> <name>" — without them that one line costs two queries
      # per event, which is most of the page's query count on a busy trip.
      @events = @vacation.events
                         .includes(:suggested_by, :children, :parent, :cost_lines,
                                   { created_by: { avatar_attachment: :blob } },
                                   reactions: { user: { avatar_attachment: :blob } })
                         .order(Arel.sql("starts_at IS NULL, starts_at ASC"))
      @stays = @vacation.stays
                        .includes(:suggested_by, { photos_attachments: :blob }, { cover_photo_attachment: :blob },
                                  { created_by: { avatar_attachment: :blob } },
                                  reactions: { user: { avatar_attachment: :blob } })
                        .order(:start_date)
      @travel_plans = @vacation.travel_plans.includes(user: { avatar_attachment: :blob }).order(:arrival_on)
    end

    # The trip's own general cost lines — money with nothing on the itinerary to
    # hang off. Loaded in *both* phases: TripHome sums them in Ruby, and the
    # Finances panel lists them, and a preplan trip can have them too (that is
    # where "we already bought the supplies" lands before there are any dates).
    @vacation.cost_lines.includes(:created_by).load

    # The Home panel ships in the HTML on *every* tab (the tabs controller only
    # unhides it), so this is built for every trip page render. It re-derives
    # what it can from the collections above rather than asking again — see
    # TripHome.
    @trip_home = TripHome.new(vacation: @vacation, user: current_user, warnings: @warnings,
                              events: @events || [], stays: @stays || [], pledges: @pledges,
                              travel_plans: @travel_plans || [],
                              date_proposals: @date_proposals || [], visions: @visions || [],
                              participants: @participants, memberships: @memberships,
                              conversation: @general_conversation, chat_unread: @chat_unread,
                              chat_posted: @chat_posted || false)
  end
end
