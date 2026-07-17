class AddEmojiToEvents < ActiveRecord::Migration[8.1]
  def change
    add_column :events, :emoji, :string
  end
end
