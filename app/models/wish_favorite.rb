class WishFavorite < ApplicationRecord
  belongs_to :user
  belongs_to :wish

  validates :wish_id, uniqueness: { scope: :user_id }
end
