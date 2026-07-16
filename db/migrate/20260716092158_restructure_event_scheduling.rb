class RestructureEventScheduling < ActiveRecord::Migration[8.1]
  def change
    rename_column :events, :scheduled_at, :starts_at
    add_column :events, :ends_at, :datetime
    add_column :events, :all_day, :boolean, null: false, default: false
    add_column :events, :location, :string
  end
end
