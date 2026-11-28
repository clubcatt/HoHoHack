class AddRibbonColorToGifts < ActiveRecord::Migration[8.1]
  def change
    add_column :gifts, :ribbon_color, :string, default: "gold", null: false
  end
end
