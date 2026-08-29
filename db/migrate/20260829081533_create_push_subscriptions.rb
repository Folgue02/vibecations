class CreatePushSubscriptions < ActiveRecord::Migration[8.1]
  # One row per browser that has agreed to receive push. A person can have
  # several (phone, laptop), and the endpoint the browser hands us is the
  # address — unique, because re-subscribing the same browser must update the
  # row rather than pile up duplicates that all deliver the same buzz.
  def change
    create_table :push_subscriptions do |t|
      t.references :user, null: false, foreign_key: true
      t.string :endpoint, null: false, limit: 500
      t.string :p256dh, null: false
      t.string :auth, null: false
      # Only so someone can tell their phone from their laptop when revoking.
      t.string :label
      t.timestamps
    end

    add_index :push_subscriptions, :endpoint, unique: true, length: 191
  end
end
