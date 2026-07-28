class CreateConversationReads < ActiveRecord::Migration[8.1]
  def change
    create_table :conversation_reads do |t|
      t.references :user, null: false, foreign_key: true
      t.references :conversation, null: false, foreign_key: true
      t.bigint :last_read_message_id, null: false, default: 0

      t.timestamps
    end

    add_index :conversation_reads, [ :user_id, :conversation_id ], unique: true
  end
end
