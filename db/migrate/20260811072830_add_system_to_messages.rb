class AddSystemToMessages < ActiveRecord::Migration[8.1]
  def change
    # Log-style lines posted by the app (e.g. "Alice added a stay"), rendered as
    # muted system lines and excluded from unread counts. See SystemMessage.
    add_column :messages, :system, :boolean, null: false, default: false
  end
end
