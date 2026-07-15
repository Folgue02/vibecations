class CreateEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :events do |t|
      t.references :vacation, null: false, foreign_key: true
      t.string :name, null: false
      t.text :description
      t.integer :kind, null: false, default: 0
      t.datetime :scheduled_at
      t.decimal :expected_price, precision: 10, scale: 2

      t.timestamps
    end
  end
end
