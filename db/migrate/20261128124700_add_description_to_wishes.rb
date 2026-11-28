class AddDescriptionToWishes < ActiveRecord::Migration[8.1]
  def change
    add_column :wishes, :description, :text
  end
end
