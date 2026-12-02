class Wish < ApplicationRecord
  STATUSES = %w[active hidden disabled].freeze
  MAX_PER_USER = 6
  DELETION_WINDOW = 24.hours

  belongs_to :user
  has_many :gift_wishes, dependent: :destroy
  has_many :gifts, through: :gift_wishes
  has_many :wish_favorites, dependent: :destroy

  validates :text, presence: true, length: { maximum: 280 }
  validates :status, inclusion: { in: STATUSES }
  validate :validate_user_wish_limit, on: :create

  attr_readonly :text

  scope :active, -> { where(status: "active") }

  def deletable_by_owner?
    fulfillments_count.zero? && !gift_wishes.exists? && created_at.present? && created_at > DELETION_WINDOW.ago
  end

  def locked_at
    return nil if deletable_by_owner? || created_at.blank?

    expiry_lock_time = created_at + DELETION_WINDOW
    first_gift_time = gift_wishes.minimum(:created_at)
    [expiry_lock_time, first_gift_time].compact.min
  end

  def self.dispersion
    counts = active.pluck(:fulfillments_count)
    return 0.0 if counts.empty?

    mean = counts.sum.to_f / counts.size
    variance = counts.sum { |c| (c - mean)**2 } / counts.size
    Math.sqrt(variance).round(2)
  end

  def recalculate_fulfillments!
    published_wishes = gift_wishes.joins(:gift).where(gifts: { status: "published" })
    update_columns(
      fulfillments_count: published_wishes.count,
      last_fulfilled_at: published_wishes.maximum(:created_at)
    )
  end

  private

  def validate_user_wish_limit
    return unless user

    if user.wishes.count >= MAX_PER_USER
      errors.add(:base, "You have submitted your maximum #{MAX_PER_USER} wishes.")
    end
  end
end
