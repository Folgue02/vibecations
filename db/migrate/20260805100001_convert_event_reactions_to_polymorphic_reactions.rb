class ConvertEventReactionsToPolymorphicReactions < ActiveRecord::Migration[8.1]
  # Reactions become polymorphic so stays can be reacted to as well as events.
  # Existing event_reactions rows are carried over as Event-typed reactions.
  def up
    create_table :reactions do |t|
      t.references :reactable, polymorphic: true, null: false
      t.references :user, null: false, foreign_key: true
      t.string :reaction, null: false
      t.timestamps
    end
    add_index :reactions, [ :reactable_type, :reactable_id, :user_id ],
              unique: true, name: "index_reactions_uniqueness"

    execute <<~SQL.squish
      INSERT INTO reactions (reactable_type, reactable_id, user_id, reaction, created_at, updated_at)
      SELECT 'Event', event_id, user_id, reaction, created_at, updated_at FROM event_reactions
    SQL

    drop_table :event_reactions
  end

  def down
    create_table :event_reactions do |t|
      t.datetime :created_at, null: false
      t.bigint :event_id, null: false
      t.string :reaction, null: false
      t.datetime :updated_at, null: false
      t.bigint :user_id, null: false
      t.index [ :event_id, :user_id ], name: "index_event_reactions_uniqueness", unique: true
      t.index [ :event_id ], name: "index_event_reactions_on_event_id"
      t.index [ :user_id ], name: "index_event_reactions_on_user_id"
    end

    execute <<~SQL.squish
      INSERT INTO event_reactions (event_id, user_id, reaction, created_at, updated_at)
      SELECT reactable_id, user_id, reaction, created_at, updated_at
      FROM reactions WHERE reactable_type = 'Event'
    SQL

    drop_table :reactions
  end
end
