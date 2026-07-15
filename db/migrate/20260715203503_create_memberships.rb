class CreateMemberships < ActiveRecord::Migration[8.1]
  def change
    create_table :memberships do |t|
      t.references :vacation, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true

      t.timestamps
    end

    # A user can only be a member of a given vacation once.
    add_index :memberships, [ :vacation_id, :user_id ], unique: true
  end
end
