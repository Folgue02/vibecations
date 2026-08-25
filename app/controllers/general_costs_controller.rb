# The trip's own cost lines: money that belongs to the vacation without belonging
# to anything on the itinerary — supplies bought before leaving, a group gift,
# travel insurance.
#
# A CostLine on an event is edited inside that event's form, several rows at a
# time, because you are describing one thing. A general cost is a record in its
# own right, so it gets a resource of its own: one line, one form, one owner.
# That is also what makes the permissions honest — anyone on the trip may add
# one, but only its author (or a finance manager) may change it, and per-line
# rules cannot be expressed through one shared multi-row editor.
#
# Everything happens in an overlay over the Finances panel, exactly as the budget
# target and pledges do (see TripPage#render_overlay).
class GeneralCostsController < ApplicationController
  include TripPage

  before_action :set_vacation, only: [ :new, :create ]
  before_action :set_line, only: [ :edit, :update, :destroy ]
  before_action :require_contributor, only: [ :new, :create ]
  before_action :require_owner, only: [ :edit, :update, :destroy ]

  def new
    # Built off CostLine, not @vacation.cost_lines: an unsaved record in that
    # association leaks into the trip page rendered under the sheet — and this
    # one would be counted, since vacation lines need no confirmation.
    @line = CostLine.new(costable: @vacation, category: :misc)
    render_overlay helpers.general_cost_form_modal(@vacation, @line)
  end

  def create
    # Built off CostLine, not @vacation.cost_lines, for the same reason #new is:
    # a rejected line left in that association is rendered by the Finances card
    # under the sheet — which crashed on edit_general_cost_path(nil) — and would
    # be counted in the total, since vacation lines need no confirmation.
    @line = CostLine.new(line_params.merge(costable: @vacation, created_by: current_user))
    if @line.save
      respond_saved to: finances_tab, notice: "Cost added."
    else
      render_overlay helpers.general_cost_form_modal(@vacation, @line), status: :unprocessable_entity
    end
  end

  def edit
    render_overlay helpers.general_cost_form_modal(@vacation, @line)
  end

  def update
    if @line.update(line_params)
      respond_saved to: finances_tab, notice: "Cost updated."
    else
      render_overlay helpers.general_cost_form_modal(@vacation, @line), status: :unprocessable_entity
    end
  end

  def destroy
    @line.destroy
    respond_saved to: finances_tab, notice: "Cost removed."
  end

  private

  def finances_tab
    vacation_path(@vacation, tab: "finances")
  end

  def set_vacation
    @vacation = Vacation.find(params[:vacation_id])
  end

  # Scoped to vacation-level lines: an event's cost line has an id too, and it is
  # not this resource's to edit — its permissions are the event's.
  def set_line
    @line = CostLine.where(costable_type: "Vacation").find(params[:id])
    @vacation = @line.costable
  end

  def require_contributor
    head :forbidden unless @vacation.can_add_general_cost?(current_user)
  end

  def require_owner
    head :forbidden unless @vacation.can_edit_general_cost?(current_user, @line)
  end

  def line_params
    params.require(:cost_line).permit(:category, :label, :amount)
  end
end
