class CreateUserIdentitiesAndAllowNullDiscordId < ActiveRecord::Migration[8.1]
  def up
    create_table :user_identities do |t|
      t.references :user, null: false, foreign_key: true
      t.string :provider, null: false
      t.string :uid, null: false
      t.string :handle, null: false
      t.string :avatar_url

      t.timestamps
    end

    add_index :user_identities, [:provider, :uid], unique: true
    add_index :user_identities, [:user_id, :provider], unique: true

    execute <<~SQL
      INSERT INTO user_identities (user_id, provider, uid, handle, avatar_url, created_at, updated_at)
      SELECT id, 'discord', discord_id, handle, avatar_url, created_at, updated_at
      FROM users
      WHERE discord_id IS NOT NULL AND discord_id != ''
    SQL

    change_column_null :users, :discord_id, true
  end

  def down
    change_column_null :users, :discord_id, false
    drop_table :user_identities
  end
end
