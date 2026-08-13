class AddCurrencyToVacations < ActiveRecord::Migration[8.1]
  def change
    add_column :vacations, :currency, :string, null: false, default: "EUR"
  end
end
