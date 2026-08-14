class StaysController < ApplicationController
  before_action :set_vacation, only: [ :new, :create ]
  before_action :set_stay, only: [ :show, :edit, :update, :destroy, :approve ]
  before_action :require_participant, only: :show
  before_action :require_contributor, only: [ :new, :create ]
  before_action :require_editor, only: [ :edit, :update, :destroy ]
  before_action :require_manager, only: :approve

  # A read-only detail page any participant can open, whether or not they may
  # edit it (the card only exposes editing). Reactors are preloaded so the
  # reaction breakdown renders without an N+1.
  def show
    @stay = Stay.includes(reactions: :user).find(@stay.id)
  end

  def new
    @stay = @vacation.stays.build
  end

  # Any participant may add a stay; a tourist's arrives as a suggestion.
  def create
    @stay = @vacation.stays.build(stay_params)
    @stay.created_by = current_user
    unless @vacation.manages_events?(current_user)
      @stay.status = :suggested
      @stay.suggested_by = current_user
    end

    if @stay.save
      attach_photos
      SystemMessage.post(@vacation, current_user, "#{@stay.suggested? ? 'suggested' : 'added'} the stay “#{@stay.name}”")
      respond_saved to: @vacation, notice: @stay.suggested? ? "Suggestion sent to the guides." : "Stay added."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit; end

  def update
    purge_selected_photos
    if @stay.update(stay_params)
      attach_photos
      respond_saved to: @vacation, notice: "Stay updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    phrase = @stay.suggested? ? "removed the suggested stay" : "removed the stay"
    name = @stay.name
    @stay.destroy
    SystemMessage.post(@vacation, current_user, "#{phrase} “#{name}”")
    redirect_to @vacation, notice: @stay.suggested? ? "Suggestion dismissed." : "Stay removed."
  end

  # A guide/author accepts a tourist's suggested stay into the plan.
  def approve
    @stay.update!(status: :confirmed)
    SystemMessage.post(@vacation, current_user, "approved the stay “#{@stay.name}”")
    redirect_to @vacation, notice: "Suggestion approved."
  end

  private

  def set_vacation
    @vacation = Vacation.find(params[:vacation_id])
  end

  def set_stay
    @stay = Stay.find(params[:id])
    @vacation = @stay.vacation
  end

  def require_participant
    head :forbidden unless @vacation.participant?(current_user)
  end

  def require_contributor
    head :forbidden unless @vacation.can_add_content?(current_user)
  end

  def require_editor
    head :forbidden unless @stay.editable_by?(current_user)
  end

  def require_manager
    head :forbidden unless @vacation.manages_events?(current_user)
  end

  def stay_params
    params.require(:stay).permit(:name, :address, :description, :start_date, :end_date, :price, :per_day,
                                 :latitude, :longitude, :cover_photo)
  end

  # Photos are attached separately so uploading more on edit appends rather than
  # replacing the existing set.
  def attach_photos
    photos = Array(params.dig(:stay, :photos)).compact_blank
    @stay.photos.attach(photos) if photos.any?
  end

  def purge_selected_photos
    Array(params.dig(:stay, :remove_photo_ids)).compact_blank.each do |id|
      @stay.photos.find_by(id: id)&.purge
    end
  end
end
