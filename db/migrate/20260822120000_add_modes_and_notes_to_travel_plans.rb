# How someone travels, and what they want to say when they don't.
#
# +mode+ is deliberately nullable: "no mode given" is a real state, and defaulting
# it to plane would have the card assert that everyone flies — including every row
# written before this column existed.
class AddModesAndNotesToTravelPlans < ActiveRecord::Migration[8.1]
  def change
    add_column :travel_plans, :arrival_mode, :string
    add_column :travel_plans, :departure_mode, :string
    add_column :travel_plans, :arrival_note, :string
    add_column :travel_plans, :departure_note, :string
  end
end
