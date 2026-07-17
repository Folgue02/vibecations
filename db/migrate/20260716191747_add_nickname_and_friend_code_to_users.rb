class AddNicknameAndFriendCodeToUsers < ActiveRecord::Migration[8.1]
  def up
    add_column :users, :nickname, :string
    add_column :users, :friend_code, :string

    # Backfill a unique 5-digit code for existing users.
    used = []
    User.reset_column_information
    User.where(friend_code: nil).find_each do |user|
      code = nil
      loop do
        code = format("%05d", SecureRandom.random_number(100_000))
        break unless used.include?(code) || User.exists?(friend_code: code)
      end
      used << code
      user.update_columns(friend_code: code)
    end

    change_column_null :users, :friend_code, false
    add_index :users, :friend_code, unique: true
  end

  def down
    remove_column :users, :friend_code
    remove_column :users, :nickname
  end
end
