class AddAnonymousPledgesToVacations < ActiveRecord::Migration[8.1]
  def change
    add_column :vacations, :anonymous_pledges, :boolean, null: false, default: false
  end
end
