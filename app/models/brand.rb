class Brand < ApplicationRecord
  include StoreOwned
  before_destroy :clear_product_brand_names
  has_many :products, dependent: :nullify
  has_one_attached :logo
  normalizes :name, with: ->(value) { value.strip.gsub(/\s+/, " ") }
  validates :name, presence: true, length: { maximum: 80 }, uniqueness: { case_sensitive: false, scope: :store_id }
  validates :description, length: { maximum: 2000 }
  validate :validate_logo
  after_update :sync_product_brand_names

  private

  def validate_logo
    return unless logo.attached?

    errors.add(:logo, "должен быть JPG, PNG или WEBP") unless logo.content_type.in?(%w[image/jpeg image/png image/webp])
    errors.add(:logo, "должен быть не больше 5 МБ") if logo.byte_size > 5.megabytes
  end

  def sync_product_brand_names
    products.update_all(brand_name: name) if saved_change_to_name?
  end

  def clear_product_brand_names
    ActiveStorage::Attachment.where(record_type: "Product", record_id: products.select(:id), name: "brand_logo").delete_all
    products.update_all(brand_name: nil)
  end
end
