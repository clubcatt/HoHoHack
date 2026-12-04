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

ActiveRecord::Schema[8.1].define(version: 2026_12_04_183000) do
  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "gift_likes", force: :cascade do |t|
    t.integer "gift_id", null: false
    t.integer "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["gift_id", "user_id"], name: "index_gift_likes_on_gift_id_and_user_id", unique: true
    t.index ["gift_id"], name: "index_gift_likes_on_gift_id"
    t.index ["user_id"], name: "index_gift_likes_on_user_id"
  end

  create_table "gift_wishes", force: :cascade do |t|
    t.integer "gift_id", null: false
    t.integer "wish_id", null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["gift_id", "wish_id"], name: "index_gift_wishes_on_gift_id_and_wish_id", unique: true
    t.index ["gift_id"], name: "index_gift_wishes_on_gift_id"
    t.index ["wish_id"], name: "index_gift_wishes_on_wish_id"
  end

  create_table "gifts", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "title", null: false
    t.string "external_url"
    t.text "notes"
    t.integer "likes_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "is_game", default: false, null: false
    t.string "status", default: "published", null: false
    t.string "wrap_color", default: "crimson", null: false
    t.integer "primary_screenshot_index", default: 0, null: false
    t.string "ribbon_color", default: "gold", null: false
    t.index ["status"], name: "index_gifts_on_status"
    t.index ["user_id"], name: "index_gifts_on_user_id"
  end

  create_table "user_achievements", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "achievement_key", null: false
    t.boolean "discord_role_synced", default: false, null: false
    t.datetime "awarded_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "achievement_key"], name: "index_user_achievements_on_user_id_and_achievement_key", unique: true
    t.index ["user_id"], name: "index_user_achievements_on_user_id"
  end

  create_table "user_identities", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "provider", null: false
    t.string "uid", null: false
    t.string "handle", null: false
    t.string "avatar_url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["provider", "uid"], name: "index_user_identities_on_provider_and_uid", unique: true
    t.index ["user_id", "provider"], name: "index_user_identities_on_user_id_and_provider", unique: true
    t.index ["user_id"], name: "index_user_identities_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "discord_id"
    t.string "handle", null: false
    t.string "avatar_url"
    t.boolean "discord_roles_opt_in", default: true, null: false
    t.boolean "is_admin", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["discord_id"], name: "index_users_on_discord_id", unique: true
    t.index ["handle"], name: "index_users_on_handle"
  end

  create_table "wish_favorites", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "wish_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "wish_id"], name: "index_wish_favorites_on_user_id_and_wish_id", unique: true
    t.index ["user_id"], name: "index_wish_favorites_on_user_id"
    t.index ["wish_id"], name: "index_wish_favorites_on_wish_id"
  end

  create_table "wishes", force: :cascade do |t|
    t.integer "user_id", null: false
    t.text "text", null: false
    t.string "status", default: "active", null: false
    t.integer "fulfillments_count", default: 0, null: false
    t.datetime "last_fulfilled_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "description"
    t.index ["status"], name: "index_wishes_on_status"
    t.index ["user_id"], name: "index_wishes_on_user_id"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "gift_likes", "gifts"
  add_foreign_key "gift_likes", "users"
  add_foreign_key "gift_wishes", "gifts"
  add_foreign_key "gift_wishes", "wishes"
  add_foreign_key "gifts", "users"
  add_foreign_key "user_achievements", "users"
  add_foreign_key "user_identities", "users"
  add_foreign_key "wish_favorites", "users"
  add_foreign_key "wish_favorites", "wishes"
  add_foreign_key "wishes", "users"
end
