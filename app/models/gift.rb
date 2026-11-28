class Gift < ApplicationRecord
  STATUSES = %w[draft published].freeze
  WRAP_COLORS = [
    { key: "crimson", label: "Crimson" },
    { key: "forest", label: "Forest" },
    { key: "midnight", label: "Midnight" },
    { key: "plum", label: "Plum" },
    { key: "gold", label: "Gold" }
  ].freeze
  VALID_WRAP_COLORS = WRAP_COLORS.map { |c| c[:key] }.freeze

  RIBBON_COLORS = [
    { key: "gold", label: "Gold" },
    { key: "silver", label: "Silver" },
    { key: "crimson", label: "Crimson" },
    { key: "emerald", label: "Emerald" },
    { key: "cream", label: "Cream" }
  ].freeze
  VALID_RIBBON_COLORS = RIBBON_COLORS.map { |c| c[:key] }.freeze

  belongs_to :user
  has_many :gift_wishes, dependent: :destroy
  has_many :wishes, through: :gift_wishes
  has_many :gift_likes, dependent: :destroy
  has_many_attached :screenshots

  validates :title, presence: true, length: { maximum: 140 }
  validates :status, inclusion: { in: STATUSES }
  validates :wrap_color, inclusion: { in: VALID_WRAP_COLORS }
  validates :ribbon_color, inclusion: { in: VALID_RIBBON_COLORS }
  validate :validate_screenshots

  scope :published, -> { where(status: "published") }
  scope :draft, -> { where(status: "draft") }

  after_commit :recalculate_associated_wishes

  def primary_screenshot
    return nil unless screenshots.attached?

    blobs = screenshots.to_a
    blobs[primary_screenshot_index.to_i] || blobs.first
  end

  def draft?
    status == "draft"
  end

  def published?
    status == "published"
  end

  private

  def recalculate_associated_wishes
    wishes.find_each(&:recalculate_fulfillments!)
  end

  def validate_screenshots
    unless screenshots.attached?
      errors.add(:screenshots, "must include at least one image") if published?
      return
    end

    if screenshots.count > 3
      errors.add(:screenshots, "cannot exceed 3 images")
    end

    screenshots.each do |image|
      if image.byte_size > 5.megabytes
        errors.add(:screenshots, "must be smaller than 5 MB each")
      end
      unless image.content_type.in?(%w[image/png image/jpeg image/gif image/webp image/svg+xml])
        errors.add(:screenshots, "must be PNG, JPG, GIF, WebP, or SVG")
      end
    end
  end
end
