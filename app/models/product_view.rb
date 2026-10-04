class ProductView < ApplicationRecord
  belongs_to :product
  validates :visitor_key, presence: true

  def self.record(product, session)
    session[:statistics_visitor] ||= SecureRandom.hex(16)
    create!(product: product, visitor_key: session[:statistics_visitor], created_at: Time.current)
  end
end
