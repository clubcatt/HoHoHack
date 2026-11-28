class AddIsGameToGifts < ActiveRecord::Migration[8.1]
  def change
    add_column :gifts, :is_game, :boolean, default: false, null: false
  end
end
