class CreateConversations < ActiveRecord::Migration[8.1]
  def change
    create_table :conversations do |t|
      t.integer :kind, null: false                    # direct / general / thread
      t.references :vacation, foreign_key: true        # null for direct
      t.string :title                                  # threads only
      t.references :created_by, foreign_key: { to_table: :users } # thread creator

      t.timestamps
    end
  end
end
