class AddPushOnDirectMessageToUsers < ActiveRecord::Migration[8.1]
  # A direct message is addressed to you personally — there is no mention to
  # wait for and no channel to catch up on later — so this defaults on, like the
  # other three.
  def change
    add_column :users, :push_on_direct_message, :boolean, null: false, default: true
  end
end
