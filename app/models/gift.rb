class Gift < ApplicationRecord
  belongs_to :user
  has_many :gift_wishes, dependent: :destroy
  has_many :wishes, through: :gift_wishes
  has_many :gift_likes, dependent: :destroy
  has_many_attached :screenshots

  validates :title, presence: true, length: { maximum: 140 }
  validate :validate_screenshots

  private

  def validate_screenshots
    return unless screenshots.attached?

    if screenshots.count > 3
      errors.add(:screenshots, "cannot exceed 3 images")
    end

    screenshots.each do |image|
      if image.byte_size > 5.megabytes
        errors.add(:screenshots, "must be smaller than 5 MB each")
      end
      unless image.content_type.in?(%w[image/png image/jpeg image/gif image/webp])
        errors.add(:screenshots, "must be PNG, JPG, GIF, or WebP")
      end
    end
  end
end
