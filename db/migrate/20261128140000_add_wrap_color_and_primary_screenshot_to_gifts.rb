class AddWrapColorAndPrimaryScreenshotToGifts < ActiveRecord::Migration[8.1]
  def change
    add_column :gifts, :wrap_color, :string, default: "crimson", null: false
    add_column :gifts, :primary_screenshot_index, :integer, default: 0, null: false
  end
end
