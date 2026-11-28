class CreateCoreSchema < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :discord_id, null: false
      t.string :handle, null: false
      t.string :avatar_url
      t.boolean :discord_roles_opt_in, default: true, null: false
      t.boolean :is_admin, default: false, null: false
      t.timestamps
    end
    add_index :users, :discord_id, unique: true
    add_index :users, :handle

    create_table :wishes do |t|
      t.references :user, null: false, foreign_key: true
      t.text :text, null: false
      t.string :status, default: "active", null: false
      t.integer :fulfillments_count, default: 0, null: false
      t.datetime :last_fulfilled_at
      t.timestamps
    end
    add_index :wishes, :status

    create_table :wish_bookmarks do |t|
      t.references :user, null: false, foreign_key: true
      t.references :wish, null: false, foreign_key: true
      t.timestamps
    end
    add_index :wish_bookmarks, [:user_id, :wish_id], unique: true

    create_table :gifts do |t|
      t.references :user, null: false, foreign_key: true
      t.string :title, null: false
      t.string :external_url
      t.text :notes
      t.integer :likes_count, default: 0, null: false
      t.timestamps
    end

    create_table :gift_wishes do |t|
      t.references :gift, null: false, foreign_key: true
      t.references :wish, null: false, foreign_key: true
      t.text :notes
      t.timestamps
    end
    add_index :gift_wishes, [:gift_id, :wish_id], unique: true

    create_table :gift_likes do |t|
      t.references :gift, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.timestamps
    end
    add_index :gift_likes, [:gift_id, :user_id], unique: true

    create_table :user_achievements do |t|
      t.references :user, null: false, foreign_key: true
      t.string :achievement_key, null: false
      t.boolean :discord_role_synced, default: false, null: false
      t.datetime :awarded_at, null: false
      t.timestamps
    end
    add_index :user_achievements, [:user_id, :achievement_key], unique: true
  end
end
