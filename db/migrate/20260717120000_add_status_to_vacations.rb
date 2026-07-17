class AddStatusToVacations < ActiveRecord::Migration[8.1]
  def change
    # Lifecycle state: planning = 0, on_course = 1, finished = 2. Existing
    # vacations default to planning, which is exactly what we want.
    add_column :vacations, :status, :integer, null: false, default: 0
  end
end
