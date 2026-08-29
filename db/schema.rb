# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_08_29_130912) do
  create_table "active_storage_attachments", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "conversation_participants", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["conversation_id", "user_id"], name: "index_conversation_participants_on_conversation_id_and_user_id", unique: true
    t.index ["conversation_id"], name: "index_conversation_participants_on_conversation_id"
    t.index ["user_id"], name: "index_conversation_participants_on_user_id"
  end

  create_table "conversation_reads", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.bigint "last_read_message_id", default: 0, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["conversation_id"], name: "index_conversation_reads_on_conversation_id"
    t.index ["user_id", "conversation_id"], name: "index_conversation_reads_on_user_id_and_conversation_id", unique: true
    t.index ["user_id"], name: "index_conversation_reads_on_user_id"
  end

  create_table "conversations", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.integer "kind", null: false
    t.string "title"
    t.datetime "updated_at", null: false
    t.bigint "vacation_id"
    t.index ["created_by_id"], name: "index_conversations_on_created_by_id"
    t.index ["vacation_id"], name: "index_conversations_on_vacation_id"
  end

  create_table "cost_lines", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.decimal "amount", precision: 10, scale: 2, default: "0.0", null: false
    t.integer "category", default: 6, null: false
    t.bigint "costable_id", null: false
    t.string "costable_type", null: false
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.string "label"
    t.datetime "updated_at", null: false
    t.index ["costable_type", "costable_id"], name: "index_cost_lines_on_costable"
    t.index ["created_by_id"], name: "index_cost_lines_on_created_by_id"
  end

  create_table "date_proposals", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "end_date", null: false
    t.string "note"
    t.bigint "proposed_by_id", null: false
    t.date "start_date", null: false
    t.datetime "updated_at", null: false
    t.bigint "vacation_id", null: false
    t.index ["proposed_by_id"], name: "index_date_proposals_on_proposed_by_id"
    t.index ["vacation_id", "proposed_by_id"], name: "index_one_date_proposal_per_user", unique: true
    t.index ["vacation_id"], name: "index_date_proposals_on_vacation_id"
  end

  create_table "events", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.boolean "all_day", default: false, null: false
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.text "description"
    t.string "emoji"
    t.datetime "ends_at"
    t.integer "kind", default: 0, null: false
    t.decimal "latitude", precision: 10, scale: 6
    t.string "location"
    t.decimal "longitude", precision: 10, scale: 6
    t.string "name", null: false
    t.bigint "parent_id"
    t.datetime "starts_at"
    t.integer "status", default: 0, null: false
    t.bigint "suggested_by_id"
    t.datetime "updated_at", null: false
    t.bigint "vacation_id", null: false
    t.index ["created_by_id"], name: "index_events_on_created_by_id"
    t.index ["parent_id"], name: "index_events_on_parent_id"
    t.index ["suggested_by_id"], name: "index_events_on_suggested_by_id"
    t.index ["vacation_id"], name: "index_events_on_vacation_id"
  end

  create_table "friendships", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "friend_id", null: false
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["friend_id"], name: "index_friendships_on_friend_id"
    t.index ["user_id", "friend_id"], name: "index_friendships_on_user_id_and_friend_id", unique: true
    t.index ["user_id"], name: "index_friendships_on_user_id"
  end

  create_table "memberships", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "invited_by_id"
    t.integer "role", default: 0, null: false
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.bigint "vacation_id", null: false
    t.index ["invited_by_id"], name: "index_memberships_on_invited_by_id"
    t.index ["user_id"], name: "index_memberships_on_user_id"
    t.index ["vacation_id", "user_id"], name: "index_memberships_on_vacation_id_and_user_id", unique: true
    t.index ["vacation_id"], name: "index_memberships_on_vacation_id"
  end

  create_table "message_references", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "label"
    t.bigint "message_id", null: false
    t.bigint "referenceable_id", null: false
    t.string "referenceable_type", null: false
    t.datetime "updated_at", null: false
    t.index ["message_id"], name: "index_message_references_on_message_id"
    t.index ["referenceable_type", "referenceable_id"], name: "idx_on_referenceable_type_referenceable_id_ef19a86740"
  end

  create_table "messages", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.text "body", null: false
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.boolean "system", default: false, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["conversation_id", "created_at"], name: "index_messages_on_conversation_id_and_created_at"
    t.index ["conversation_id"], name: "index_messages_on_conversation_id"
    t.index ["user_id"], name: "index_messages_on_user_id"
  end

  create_table "notifications", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "kind", default: 0, null: false
    t.bigint "message_id", null: false
    t.datetime "read_at"
    t.bigint "recipient_id", null: false
    t.datetime "updated_at", null: false
    t.index ["message_id"], name: "index_notifications_on_message_id"
    t.index ["recipient_id", "read_at"], name: "index_notifications_on_recipient_id_and_read_at"
    t.index ["recipient_id"], name: "index_notifications_on_recipient_id"
  end

  create_table "pledges", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.decimal "amount", precision: 10, scale: 2, default: "0.0", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.bigint "vacation_id", null: false
    t.index ["user_id"], name: "index_pledges_on_user_id"
    t.index ["vacation_id", "user_id"], name: "index_pledges_on_vacation_id_and_user_id", unique: true
    t.index ["vacation_id"], name: "index_pledges_on_vacation_id"
  end

  create_table "preparation_items", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.boolean "done", default: false, null: false
    t.date "due_on"
    t.integer "kind", default: 0, null: false
    t.string "text", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.bigint "vacation_id", null: false
    t.index ["user_id"], name: "index_preparation_items_on_user_id"
    t.index ["vacation_id", "user_id"], name: "index_preparation_items_on_vacation_id_and_user_id"
    t.index ["vacation_id"], name: "index_preparation_items_on_vacation_id"
  end

  create_table "push_subscriptions", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.string "auth", null: false
    t.datetime "created_at", null: false
    t.string "endpoint", limit: 500, null: false
    t.string "label"
    t.string "p256dh", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["endpoint"], name: "index_push_subscriptions_on_endpoint", unique: true, length: 191
    t.index ["user_id"], name: "index_push_subscriptions_on_user_id"
  end

  create_table "reactions", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "reactable_id", null: false
    t.string "reactable_type", null: false
    t.string "reaction", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["reactable_type", "reactable_id", "user_id"], name: "index_reactions_uniqueness", unique: true
    t.index ["reactable_type", "reactable_id"], name: "index_reactions_on_reactable"
    t.index ["user_id"], name: "index_reactions_on_user_id"
  end

  create_table "stays", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.string "address"
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.text "description"
    t.date "end_date", null: false
    t.decimal "latitude", precision: 10, scale: 6
    t.decimal "longitude", precision: 10, scale: 6
    t.string "name", null: false
    t.boolean "per_day", default: false, null: false
    t.decimal "price", precision: 10, scale: 2
    t.date "start_date", null: false
    t.integer "status", default: 0, null: false
    t.bigint "suggested_by_id"
    t.datetime "updated_at", null: false
    t.bigint "vacation_id", null: false
    t.index ["created_by_id"], name: "index_stays_on_created_by_id"
    t.index ["suggested_by_id"], name: "index_stays_on_suggested_by_id"
    t.index ["vacation_id"], name: "index_stays_on_vacation_id"
  end

  create_table "travel_plans", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.decimal "arrival_latitude", precision: 10, scale: 6
    t.decimal "arrival_longitude", precision: 10, scale: 6
    t.string "arrival_mode"
    t.string "arrival_note"
    t.date "arrival_on"
    t.string "arrival_place"
    t.string "arrival_reference"
    t.string "arrival_state", default: "unset", null: false
    t.time "arrival_time"
    t.datetime "created_at", null: false
    t.decimal "departure_latitude", precision: 10, scale: 6
    t.decimal "departure_longitude", precision: 10, scale: 6
    t.string "departure_mode"
    t.string "departure_note"
    t.date "departure_on"
    t.string "departure_place"
    t.string "departure_reference"
    t.string "departure_state", default: "unset", null: false
    t.time "departure_time"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.bigint "vacation_id", null: false
    t.index ["user_id"], name: "index_travel_plans_on_user_id"
    t.index ["vacation_id", "user_id"], name: "index_travel_plans_on_vacation_id_and_user_id", unique: true
    t.index ["vacation_id"], name: "index_travel_plans_on_vacation_id"
  end

  create_table "users", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.boolean "accepts_friend_requests", default: true, null: false
    t.string "bio", limit: 300
    t.datetime "created_at", null: false
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "friend_code", null: false
    t.boolean "hide_trip_tips", default: false, null: false
    t.string "nickname"
    t.text "preferences"
    t.boolean "push_on_direct_message", default: true, null: false
    t.boolean "push_on_friend_request", default: true, null: false
    t.boolean "push_on_invitation", default: true, null: false
    t.boolean "push_on_mention", default: true, null: false
    t.datetime "remember_created_at"
    t.datetime "reset_password_sent_at"
    t.string "reset_password_token"
    t.string "theme", default: "light", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["friend_code"], name: "index_users_on_friend_code", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  create_table "vacations", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.boolean "allow_suggestions", default: true, null: false
    t.boolean "anonymous_pledges", default: false, null: false
    t.bigint "author_id", null: false
    t.decimal "budget", precision: 10, scale: 2
    t.datetime "created_at", null: false
    t.string "currency", default: "EUR", null: false
    t.text "description"
    t.date "end_date"
    t.boolean "guides_appoint_guides", default: false, null: false
    t.boolean "guides_manage_lifecycle", default: true, null: false
    t.integer "invite_policy", default: 1, null: false
    t.boolean "lock_finances_when_started", default: true, null: false
    t.boolean "lock_itinerary_when_started", default: false, null: false
    t.boolean "lock_travel_when_started", default: false, null: false
    t.string "name", null: false
    t.boolean "reactions_enabled", default: true, null: false
    t.date "start_date"
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["author_id"], name: "index_vacations_on_author_id"
  end

  create_table "visions", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.bigint "proposed_by_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "vacation_id", null: false
    t.index ["proposed_by_id"], name: "index_visions_on_proposed_by_id"
    t.index ["vacation_id", "proposed_by_id"], name: "index_one_vision_per_user", unique: true
    t.index ["vacation_id"], name: "index_visions_on_vacation_id"
  end

  create_table "votes", charset: "utf8mb4", collation: "utf8mb4_uca1400_ai_ci", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.bigint "vacation_id", null: false
    t.bigint "votable_id", null: false
    t.string "votable_type", null: false
    t.index ["user_id", "vacation_id", "votable_type"], name: "index_votes_single_choice", unique: true
    t.index ["user_id"], name: "index_votes_on_user_id"
    t.index ["vacation_id"], name: "index_votes_on_vacation_id"
    t.index ["votable_type", "votable_id"], name: "index_votes_on_votable"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "conversation_participants", "conversations"
  add_foreign_key "conversation_participants", "users"
  add_foreign_key "conversation_reads", "conversations"
  add_foreign_key "conversation_reads", "users"
  add_foreign_key "conversations", "users", column: "created_by_id"
  add_foreign_key "conversations", "vacations"
  add_foreign_key "cost_lines", "users", column: "created_by_id"
  add_foreign_key "date_proposals", "users", column: "proposed_by_id"
  add_foreign_key "date_proposals", "vacations"
  add_foreign_key "events", "events", column: "parent_id", on_delete: :nullify
  add_foreign_key "events", "users", column: "created_by_id"
  add_foreign_key "events", "users", column: "suggested_by_id", on_delete: :nullify
  add_foreign_key "events", "vacations"
  add_foreign_key "friendships", "users"
  add_foreign_key "friendships", "users", column: "friend_id"
  add_foreign_key "memberships", "users"
  add_foreign_key "memberships", "users", column: "invited_by_id"
  add_foreign_key "memberships", "vacations"
  add_foreign_key "message_references", "messages"
  add_foreign_key "messages", "conversations"
  add_foreign_key "messages", "users"
  add_foreign_key "notifications", "messages"
  add_foreign_key "notifications", "users", column: "recipient_id"
  add_foreign_key "pledges", "users"
  add_foreign_key "pledges", "vacations"
  add_foreign_key "preparation_items", "users"
  add_foreign_key "preparation_items", "vacations"
  add_foreign_key "push_subscriptions", "users"
  add_foreign_key "reactions", "users"
  add_foreign_key "stays", "users", column: "created_by_id"
  add_foreign_key "stays", "users", column: "suggested_by_id", on_delete: :nullify
  add_foreign_key "stays", "vacations"
  add_foreign_key "travel_plans", "users"
  add_foreign_key "travel_plans", "vacations"
  add_foreign_key "vacations", "users", column: "author_id"
  add_foreign_key "visions", "users", column: "proposed_by_id"
  add_foreign_key "visions", "vacations"
  add_foreign_key "votes", "users"
  add_foreign_key "votes", "vacations"
end
