class Banner < ApplicationRecord
  include StoreOwned
  validates :store_id, uniqueness: true
  MAX_SLIDES = 6

  has_many :slides, -> { order(:position, :id) }, class_name: "BannerSlide", inverse_of: :banner, dependent: :destroy
  accepts_nested_attributes_for :slides, allow_destroy: true,
    reject_if: ->(attributes) { attributes["id"].blank? && attributes["image"].blank? }

  validates :title, :button_text, presence: true
  validates :title, length: { maximum: 150 }
  validates :description, length: { maximum: 500 }
  validates :eyebrow, :caption, :button_text, length: { maximum: 80 }
  validates_associated :slides
  validate :slide_limit

  private

  def slide_limit
    errors.add(:base, "Можно добавить не больше #{MAX_SLIDES} изображений.") if slides.reject(&:marked_for_destruction?).size > MAX_SLIDES
  end
end
