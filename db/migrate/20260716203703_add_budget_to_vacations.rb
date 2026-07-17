class AddBudgetToVacations < ActiveRecord::Migration[8.1]
  def change
    add_column :vacations, :budget, :decimal, precision: 10, scale: 2
  end
end
