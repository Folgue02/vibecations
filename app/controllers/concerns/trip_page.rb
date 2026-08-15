# Loads everything the trip page (vacations/show) renders, so a controller other
# than VacationsController can answer with the trip page itself instead of a
# standalone page: `load_trip_page(@event.vacation)` + `render template:
# "vacations/show"`. Pair it with @modal (see the layout) to render that page
# with a sheet already open — no redirect, no query param, no extra request.
#
# The preplan branch returns early, exactly as vacations#show did: a trip that
# hasn't been dated yet has no events, stays or travel plans to load.
module TripPage
  extend ActiveSupport::Concern

  private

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
