# The "What you can do" block on trip Home is teaching, not trip data — so
# hiding it is a preference of the *person*, across every trip they're on,
# rather than a per-trip setting. Restorable from Settings › Appearance.
class AddHideTripTipsToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :hide_trip_tips, :boolean, default: false, null: false
  end
end
