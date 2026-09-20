class Product < ApplicationRecord
  belongs_to :category, optional: true
  has_one_attached :image

  enum :status, { draft: 0, published: 1, archived: 2 }, default: :draft

  validates :name, :price, presence: true
  validates :price, numericality: { greater_than_or_equal_to: 0 }

  scope :visible, -> { published.order(created_at: :desc) }
  scope :in_category, ->(category_id) { where(category_id:) if category_id.present? }
  scope :under_price, ->(max_price) { where(price: ..max_price) if max_price.present? }
  scope :with_size, ->(size) { where("sizes @> ARRAY[?]::varchar[]", size) if size.present? }

  def sizes=(value)
    value = value.split(/[\s,]+/) if value.is_a?(String)
    super(Array(value).reject(&:blank?))
  end
end
