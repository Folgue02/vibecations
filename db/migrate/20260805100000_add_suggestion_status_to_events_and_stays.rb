class AddSuggestionStatusToEventsAndStays < ActiveRecord::Migration[8.1]
  def change
    # 0 = confirmed (default; all existing content was added by managers),
    # 1 = suggested (proposed by a tourist, awaiting a guide's approval).
    add_column :events, :status, :integer, default: 0, null: false
    add_reference :events, :suggested_by, null: true,
                  foreign_key: { to_table: :users, on_delete: :nullify }

    add_column :stays, :status, :integer, default: 0, null: false
    add_reference :stays, :suggested_by, null: true,
                  foreign_key: { to_table: :users, on_delete: :nullify }
  end
end
