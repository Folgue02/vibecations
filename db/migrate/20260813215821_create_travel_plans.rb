class CreateTravelPlans < ActiveRecord::Migration[8.1]
  def change
    create_table :travel_plans do |t|
      t.references :vacation, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true

      # Both legs are optional; a leg needs a day, its time and place are optional.
      # Places are geocoded like event locations.
      t.date :arrival_on
      t.time :arrival_time
      t.string :arrival_place
      t.decimal :arrival_latitude, precision: 10, scale: 6
      t.decimal :arrival_longitude, precision: 10, scale: 6

      t.date :departure_on
      t.time :departure_time
      t.string :departure_place
      t.decimal :departure_latitude, precision: 10, scale: 6
      t.decimal :departure_longitude, precision: 10, scale: 6

      t.timestamps
    end
    # One travel plan per person per trip.
    add_index :travel_plans, [ :vacation_id, :user_id ], unique: true
  end
end
