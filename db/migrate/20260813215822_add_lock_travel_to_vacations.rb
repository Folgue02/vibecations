class AddLockTravelToVacations < ActiveRecord::Migration[8.1]
  def change
    add_column :vacations, :lock_travel_when_started, :boolean, null: false, default: false
  end
end
