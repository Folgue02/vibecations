class CreateMessageReferences < ActiveRecord::Migration[8.1]
  def change
    create_table :message_references do |t|
      t.references :message, null: false, foreign_key: true
      # Polymorphic target stored WITHOUT a foreign key, so deleting the target
      # (a user now; events/stays later) leaves a dangling reference that renders
      # as broken instead of cascading and taking the message with it.
      t.string :referenceable_type, null: false
      t.bigint :referenceable_id, null: false

      t.timestamps
    end

    add_index :message_references, [ :referenceable_type, :referenceable_id ]
  end
end
