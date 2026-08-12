class AddCreatedByToEventsAndStays < ActiveRecord::Migration[8.1]
  def up
    add_reference :events, :created_by, foreign_key: { to_table: :users }, null: true
    add_reference :stays, :created_by, foreign_key: { to_table: :users }, null: true

    # Backfill: the best record we have of who made an existing item is its
    # proposer (set only for items that came in as suggestions).
    execute "UPDATE events SET created_by_id = suggested_by_id WHERE suggested_by_id IS NOT NULL"
    execute "UPDATE stays  SET created_by_id = suggested_by_id WHERE suggested_by_id IS NOT NULL"
  end

  def down
    remove_reference :events, :created_by, foreign_key: { to_table: :users }
    remove_reference :stays, :created_by, foreign_key: { to_table: :users }
  end
end
