class RenameWishBookmarksToWishFavorites < ActiveRecord::Migration[8.1]
  def change
    rename_table :wish_bookmarks, :wish_favorites
  end
end
