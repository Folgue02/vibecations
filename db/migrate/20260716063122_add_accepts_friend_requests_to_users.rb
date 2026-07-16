class AddAcceptsFriendRequestsToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :accepts_friend_requests, :boolean, null: false, default: true
  end
end
