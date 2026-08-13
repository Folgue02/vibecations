class ReworkFinancesToCostLines < ActiveRecord::Migration[8.1]
  # Replaces the old finances (a single expected_price per event + a free-form
  # Expense list) with typed, itemised cost lines that hang off an event or the
  # vacation itself. Existing data is folded into "misc" cost lines.
  def up
    create_table :cost_lines do |t|
      t.references :costable, polymorphic: true, null: false
      t.integer :category, null: false, default: 6 # misc
      t.decimal :amount, precision: 10, scale: 2, null: false, default: 0
      t.string :label
      t.timestamps
    end

    # Each event's single expected_price becomes one "misc" cost line.
    execute <<~SQL.squish
      INSERT INTO cost_lines (costable_type, costable_id, category, amount, created_at, updated_at)
      SELECT 'Event', id, 6, expected_price, NOW(), NOW()
      FROM events
      WHERE expected_price IS NOT NULL AND expected_price > 0
    SQL

    # Each free-form vacation expense becomes a vacation-level cost line, its name
    # preserved as the line's label.
    execute <<~SQL.squish
      INSERT INTO cost_lines (costable_type, costable_id, category, amount, label, created_at, updated_at)
      SELECT 'Vacation', vacation_id, 6, amount, name, created_at, updated_at
      FROM expenses
    SQL

    remove_column :events, :expected_price
    drop_table :expenses
  end

  # Best-effort reverse: structure is restored, and cost lines are folded back
  # into expected_price (per event) and expenses (per vacation). Category is lost.
  def down
    add_column :events, :expected_price, :decimal, precision: 10, scale: 2

    create_table :expenses do |t|
      t.decimal :amount, precision: 10, scale: 2, null: false, default: 0
      t.string :name, null: false
      t.references :vacation, null: false
      t.timestamps
    end

    execute <<~SQL.squish
      UPDATE events e SET expected_price = (
        SELECT SUM(amount) FROM cost_lines
        WHERE costable_type = 'Event' AND costable_id = e.id
      )
    SQL

    execute <<~SQL.squish
      INSERT INTO expenses (vacation_id, name, amount, created_at, updated_at)
      SELECT costable_id, COALESCE(label, 'Expense'), amount, created_at, updated_at
      FROM cost_lines WHERE costable_type = 'Vacation'
    SQL

    drop_table :cost_lines
  end
end
