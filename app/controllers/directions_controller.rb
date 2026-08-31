# "Directions to X" — the three external map apps, on three real buttons.
#
# They used to be three monogram chips in the map popup, then a menu folded into
# it. A popup is 300px of bubble sitting on a map; a choice of three destinations
# with names and icons belongs in a sheet, where it can be read.
class DirectionsController < ApplicationController
  include TripPage

  before_action :set_vacation
  before_action :require_participant

  def show
    lat = params[:lat]
    lng = params[:lng]
    return redirect_to vacation_path(@vacation, tab: "map") if lat.blank? || lng.blank?

    render_overlay({
      tab: "map",
      title: params[:label].presence ? "Directions to #{params[:label]}" : "Directions",
      partial: "maps/directions_sheet",
      locals: { lat: lat, lng: lng }
    })
  end

  private

  def set_vacation
    @vacation = Vacation.find(params[:vacation_id])
  end

  def require_participant
    head :forbidden unless @vacation.participant?(current_user)
  end
end
