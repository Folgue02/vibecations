class AddRolesAndStatusToMemberships < ActiveRecord::Migration[8.1]
  def change
    add_column :memberships, :role, :integer, null: false, default: 0
    add_column :memberships, :status, :integer, null: false, default: 0
    add_reference :memberships, :invited_by, foreign_key: { to_table: :users }, null: true

    # Existing memberships are already accepted members (status enum: accepted = 1).
    up_only { execute("UPDATE memberships SET status = 1") }
  end
end
