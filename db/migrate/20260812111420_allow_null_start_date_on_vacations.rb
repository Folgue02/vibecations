class AllowNullStartDateOnVacations < ActiveRecord::Migration[8.1]
  def up
    # Preplan trips exist before dates are decided, so start_date can be blank
    # (the model still requires it in every other state).
    change_column_null :vacations, :start_date, true
  end

  def down
    change_column_null :vacations, :start_date, false
  end
end
