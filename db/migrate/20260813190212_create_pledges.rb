class CreatePledges < ActiveRecord::Migration[8.1]
  def change
    create_table :pledges do |t|
      t.references :vacation, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.decimal :amount, precision: 10, scale: 2, null: false, default: 0

      t.timestamps
    end
    # One pledge per person per trip.
    add_index :pledges, [ :vacation_id, :user_id ], unique: true
  end
end
