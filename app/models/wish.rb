class Wish < ApplicationRecord
  STATUSES = %w[active hidden disabled].freeze

  belongs_to :user
  has_many :gift_wishes, dependent: :destroy
  has_many :gifts, through: :gift_wishes
  has_many :wish_bookmarks, dependent: :destroy

  validates :text, presence: true, length: { maximum: 280 }
  validates :status, inclusion: { in: STATUSES }

  attr_readonly :text

  scope :active, -> { where(status: "active") }

  def self.dispersion
    counts = active.pluck(:fulfillments_count)
    return 0.0 if counts.empty?

    mean = counts.sum.to_f / counts.size
    variance = counts.sum { |c| (c - mean)**2 } / counts.size
    Math.sqrt(variance).round(2)
  end

  def recalculate_fulfillments!
    update_columns(
      fulfillments_count: gift_wishes.count,
      last_fulfilled_at: gift_wishes.maximum(:created_at)
    )
  end
end
