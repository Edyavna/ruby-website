class BannerSlide < ApplicationRecord
  include StoreAttachmentOwnership
  delegate :store, to: :banner, allow_nil: true
  belongs_to :banner, inverse_of: :slides
  has_one_attached :image

  validates :alt, length: { maximum: 180 }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than: Banner::MAX_SLIDES }
  validates :crop_x, :crop_y, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }
  validates :zoom, numericality: { greater_than_or_equal_to: 1, less_than_or_equal_to: 3 }
  validate :image_format

  private

  def image_format
    unless image.attached?
      errors.add(:image, "нужно выбрать")
      return
    end
    errors.add(:image, "должно быть JPG, PNG или WEBP") unless Product::IMAGE_CONTENT_TYPES.include?(image.blob.content_type)
    errors.add(:image, "не должно превышать 10 МБ") if image.blob.byte_size > 10.megabytes
  end
end
