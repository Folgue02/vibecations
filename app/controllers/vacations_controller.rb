class VacationsController < ApplicationController
  before_action :set_vacation, only: [ :show, :edit, :update, :destroy, :start, :finish, :revert_to_planning, :reopen, :begin_planning ]
  before_action :require_participant, only: :show
  before_action :require_author, only: [ :edit, :update, :destroy, :begin_planning ]
  before_action :require_lifecycle_manager, only: [ :start, :finish, :revert_to_planning, :reopen ]

  def index
    # Preloaded so each card can show its banner and member avatars without an
    # N+1 (see Vacation#participant_list).
    preloads = [ :author, { memberships: :user }, { banner_photo_attachment: :blob } ]
    @vacations = current_user.vacations.includes(*preloads).order(start_date: :desc)
    @joined_vacations = current_user.joined_vacations
                                    .includes(*preloads)
                                    .where.not(author_id: current_user.id)
                                    .order(start_date: :desc)
    @invitations = current_user.pending_vacation_invitations
  end

  def show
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

  def new
    @preplan = params[:mode] == "preplan"
    @vacation = current_user.vacations.build(status: @preplan ? :preplan : :planning)
  end

  def create
    @preplan = params[:mode] == "preplan"
    # In preplan the dates and description are decided later by vote, so only the
    # name (and invites) are taken now.
    attributes = @preplan ? vacation_params.slice(:name, :banner_photo) : vacation_params

    @vacation = CreateVacation.call(
      author: current_user,
      attributes: attributes,
      member_ids: params[:vacation][:member_ids],
      status: @preplan ? :preplan : :planning
    )

    if @vacation.persisted?
      redirect_to @vacation, notice: @preplan ? "Trip idea created — invite people and start deciding." : "Vacation created."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def begin_planning
    return reject_transition unless @vacation.can_begin_planning?

    @vacation.planning!
    SystemMessage.post(@vacation, current_user, "kicked off planning — dates and vision are locked in")
    redirect_to @vacation, notice: "#{@vacation.name} is now in planning!"
  end

  def edit; end

  def update
    # A finished trip's dates are locked; the author reopens it to change them.
    attrs = @vacation.finished? ? vacation_params.except(:start_date, :end_date) : vacation_params
    before_range = [ @vacation.start_date, @vacation.end_date ]

    if @vacation.update(attrs)
      if [ @vacation.start_date, @vacation.end_date ] != before_range
        SystemMessage.post(@vacation, current_user, "changed the trip dates to #{trip_date_range(@vacation)}")
      end
      respond_saved to: @vacation, notice: "Vacation updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @vacation.destroy
    redirect_to vacations_path, notice: "Vacation deleted."
  end

  # ---- Lifecycle transitions (author only) -------------------------------
  def start
    return reject_transition unless @vacation.can_start?

    @vacation.on_course!
    SystemMessage.post(@vacation, current_user, "started the trip")
    redirect_to @vacation, notice: "#{@vacation.name} is now on course. Have a great trip!"
  end

  def finish
    return reject_transition unless @vacation.can_finish?

    @vacation.finished!
    SystemMessage.post(@vacation, current_user, "finished the trip")
    redirect_to @vacation, notice: "#{@vacation.name} is finished."
  end

  def revert_to_planning
    return reject_transition unless @vacation.can_revert_to_planning?

    @vacation.planning!
    SystemMessage.post(@vacation, current_user, "moved the trip back to planning")
    redirect_to @vacation, notice: "#{@vacation.name} is back in planning."
  end

  def reopen
    return reject_transition unless @vacation.can_reopen?

    @vacation.on_course!
    SystemMessage.post(@vacation, current_user, "reopened the trip")
    redirect_to @vacation, notice: "#{@vacation.name} is on course again."
  end

  private

  def trip_date_range(vacation)
    if vacation.end_date
      "#{vacation.start_date.strftime('%b %-d')} – #{vacation.end_date.strftime('%b %-d, %Y')}"
    else
      "#{vacation.start_date.strftime('%b %-d, %Y')} (open-ended)"
    end
  end

  def reject_transition
    redirect_to @vacation, alert: "That change isn't allowed right now."
  end

  def set_vacation
    @vacation = Vacation.find(params[:id])
  end

  def require_participant
    head :forbidden unless @vacation.participant?(current_user)
  end

  def require_author
    head :forbidden unless @vacation.author_id == current_user.id
  end

  def require_lifecycle_manager
    head :forbidden unless @vacation.can_manage_lifecycle?(current_user)
  end

  def vacation_params
    params.require(:vacation)
          .permit(:name, :description, :start_date, :end_date, :banner_photo)
  end
end
