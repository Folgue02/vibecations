# The target's name at the time the reference was made, so a chip whose target
# is later deleted can still show what it pointed at instead of "unknown".
# Nullable on purpose: rows written before this column render the old fallback,
# so no backfill is needed.
class AddLabelToMessageReferences < ActiveRecord::Migration[8.1]
  def change
    add_column :message_references, :label, :string
  end
end
