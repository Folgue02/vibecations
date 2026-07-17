class CreateStays < ActiveRecord::Migration[8.1]
  def change
    create_table :stays do |t|
      t.references :vacation, null: false, foreign_key: true
      t.string :name, null: false
      t.string :address
      t.text :description
      t.date :start_date, null: false
      t.date :end_date, null: false
      t.decimal :price, precision: 10, scale: 2
      t.boolean :per_day, null: false, default: false

      t.timestamps
    end
  end
end
