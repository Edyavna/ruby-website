class ProductVariant < ApplicationRecord
  belongs_to :product, inverse_of: :product_variants

  validates :size, length: { maximum: 30 }, uniqueness: { scope: :product_id }
  validates :quantity, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 99_999 }
end
