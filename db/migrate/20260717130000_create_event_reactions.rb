class CreateEventReactions < ActiveRecord::Migration[8.1]
  def change
    create_table :event_reactions do |t|
      t.references :event, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.string :reaction, null: false

      t.timestamps
    end

    # A person holds at most one reaction per event.
    add_index :event_reactions, [ :event_id, :user_id ], unique: true,
              name: "index_event_reactions_uniqueness"
  end
end
