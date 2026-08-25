class AddCreatedByToCostLines < ActiveRecord::Migration[8.1]
  # Nullable on purpose: every line that exists today was entered through an
  # event's form, where the event already records who created it, and inventing
  # an author for them would be a guess. Only general (vacation-level) lines set
  # it — see GeneralCostsController.
  def change
    add_reference :cost_lines, :created_by, null: true,
                  foreign_key: { to_table: :users }
  end
end
