ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

class ActiveSupport::TestCase
  self.use_transactional_tests = true

  def create_search_product(attributes = {})
    category = Category.find_or_create_by!(name: "Поисковая коллекция")
    Product.create!({
      name: "Футболка Essential",
      color: "Молочный",
      description: "Плотный хлопок",
      category: category,
      price: 2900,
      sizes: %w[S M],
      status: :published
    }.merge(attributes))
  end
end

class ActionDispatch::IntegrationTest
  setup do
    # Login rate limits must count requests within a test, not across unrelated tests.
    Rails.cache.clear
  end
end
