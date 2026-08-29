class AddPushPreferencesToUsers < ActiveRecord::Migration[8.1]
  # What a person is willing to be interrupted for. Defaults match the bell:
  # the three things the notification centre already shows. Nothing is pushed
  # until they grant permission in the browser anyway — these decide what is
  # sent once they have.
  def change
    add_column :users, :push_on_mention, :boolean, null: false, default: true
    add_column :users, :push_on_invitation, :boolean, null: false, default: true
    add_column :users, :push_on_friend_request, :boolean, null: false, default: true
  end
end
