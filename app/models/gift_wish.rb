class GiftWish < ApplicationRecord
  belongs_to :gift
  belongs_to :wish

  validates :wish_id, uniqueness: { scope: :gift_id }

  after_commit :sync_wish_counters

  private

  def sync_wish_counters
    wish&.recalculate_fulfillments!
  end
end
