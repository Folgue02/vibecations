class StaysController < ApplicationController
  before_action :set_vacation, only: [ :new, :create ]
  before_action :set_stay, only: [ :edit, :update, :destroy ]
  before_action :require_stay_manager

  def new
    @stay = @vacation.stays.build
  end

  def create
    @stay = @vacation.stays.build(stay_params)

    if @stay.save
      attach_photos
      redirect_to @vacation, notice: "Stay added."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit; end

  def update
    purge_selected_photos
    if @stay.update(stay_params)
      attach_photos
      redirect_to @vacation, notice: "Stay updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @stay.destroy
    redirect_to @vacation, notice: "Stay removed."
  end

  private

  def set_vacation
    @vacation = Vacation.find(params[:vacation_id])
  end

  def set_stay
    @stay = Stay.find(params[:id])
    @vacation = @stay.vacation
  end

  def require_stay_manager
    head :forbidden unless @vacation.manages_events?(current_user)
  end

  def stay_params
    params.require(:stay).permit(:name, :address, :description, :start_date, :end_date, :price, :per_day)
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
