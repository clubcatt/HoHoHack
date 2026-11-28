class AddStatusToGifts < ActiveRecord::Migration[8.1]
  def change
    add_column :gifts, :status, :string, default: "published", null: false
    add_index :gifts, :status
  end
end
