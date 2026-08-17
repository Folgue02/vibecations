# Lets a controller other than VacationsController answer with the trip page
# itself instead of a standalone page.
#
# `render_overlay` is the one every trip-scoped detail/form action uses: a
# click-through (a Turbo frame request) gets just the dialog, direct navigation
# gets the trip page with that dialog already open — no redirect, no query
# param, no extra request. `load_trip_page` is the half that fills in every ivar
# vacations/show reads.
#
# The preplan branch returns early, exactly as vacations#show did: a trip that
# hasn't been dated yet has no events, stays or travel plans to load.
module TripPage
  extend ActiveSupport::Concern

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
    # The tab anchor matters: the trip page picks its panel from the URL hash, so
    # a deep link that drops it would land you on the default tab after saving.
    # Pass `tab:` in the modal spec for anything that doesn't live under Events.
    @modal = modal.merge(canonical_path: vacation_path(@vacation, anchor: modal[:tab]))
    load_trip_page(@vacation)
    render template: "vacations/show", status: status
  end

  def load_trip_page(vacation)
    @vacation = vacation
    @general_conversation = @vacation.general_conversation
    @threads = @vacation.threads.includes(:created_by)
    @chat_unread = ConversationRead.unread_counts(current_user, [ @general_conversation.id, *@threads.map(&:id) ])
    @warnings = VacationWarnings.new(@vacation)
    @pledges = @vacation.pledges.includes(user: { avatar_attachment: :blob })

    if @vacation.preplan?
      @date_proposals = @vacation.date_proposals.includes(:proposed_by, votes: :user).order(:start_date)
      @visions = @vacation.visions.includes(:proposed_by, votes: :user).order(:created_at)
      return
    end

    @events = @vacation.events
                       .includes(:suggested_by, :children, :parent, :cost_lines, reactions: { user: { avatar_attachment: :blob } })
                       .order(Arel.sql("starts_at IS NULL, starts_at ASC"))
    @stays = @vacation.stays
                      .includes(:suggested_by, { photos_attachments: :blob }, reactions: { user: { avatar_attachment: :blob } })
                      .order(:start_date)
    @travel_plans = @vacation.travel_plans.includes(user: { avatar_attachment: :blob }).order(:arrival_on)
  end
end
