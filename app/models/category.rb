class Category < ApplicationRecord
  include StoreOwned
  has_many :products, dependent: :restrict_with_error

  validates :name, presence: true, uniqueness: { scope: :store_id }, length: { maximum: 80 }
end

