class CreateVacations < ActiveRecord::Migration[8.1]
  def change
    create_table :vacations do |t|
      t.string :name, null: false
      t.text :description
      t.date :start_date, null: false
      t.date :end_date
      t.references :author, null: false, foreign_key: { to_table: :users }

      t.timestamps
    end
  end
end
