class AddProfileFieldsToUsers < ActiveRecord::Migration[8.1]
  # Public profile fields: a short free-text bio and self-declared "vibe" tags
  # (stored as a JSON array of keys from User::VIBES).
  def change
    add_column :users, :bio, :string, limit: 300
    add_column :users, :preferences, :text
  end
end
