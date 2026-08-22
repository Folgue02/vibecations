# A travel leg gains an explicit answer. Before this, a blank arrival meant two
# different things — "hasn't told us yet" and "lives here, isn't travelling" —
# and every surface read both as silence. The state says which; the date stays
# the payload of a scheduled leg.
class AddStatesAndReferencesToTravelPlans < ActiveRecord::Migration[8.1]
  def up
    add_column :travel_plans, :arrival_state, :string, null: false, default: "unset"
    add_column :travel_plans, :departure_state, :string, null: false, default: "unset"
    add_column :travel_plans, :arrival_reference, :string
    add_column :travel_plans, :departure_reference, :string

    # Existing rows only ever expressed "scheduled" — a date was the only way to
    # say anything at all, so a date present means scheduled and nothing else.
    execute "UPDATE travel_plans SET arrival_state = 'scheduled' WHERE arrival_on IS NOT NULL"
    execute "UPDATE travel_plans SET departure_state = 'scheduled' WHERE departure_on IS NOT NULL"
  end

  def down
    remove_column :travel_plans, :arrival_state
    remove_column :travel_plans, :departure_state
    remove_column :travel_plans, :arrival_reference
    remove_column :travel_plans, :departure_reference
  end
end
