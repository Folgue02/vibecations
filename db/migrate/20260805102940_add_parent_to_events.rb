class AddParentToEvents < ActiveRecord::Migration[8.1]
  # A place is a container event; its activities point at it via parent_id.
  # Self-referential, nullable (top-level events have no parent). Deleting a
  # place cascades to its children (enforced in the model; nullify at the DB so a
  # stray delete can't orphan a row into a dangling FK).
  def change
    add_reference :events, :parent, null: true,
                  foreign_key: { to_table: :events, on_delete: :nullify }
  end
end
