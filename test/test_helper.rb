ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

class ActiveSupport::TestCase
  self.use_transactional_tests = true

  setup do
    Current.store = Store.find_by(slug: "main") || Store.create!(name: "LINE objects", slug: "main", legacy_browser_state: true)
    %w[www.example.com example.com localhost].each { |host| Current.store.store_domains.find_or_create_by!(hostname: host) }
  end

  teardown { Current.reset }

  def create_admin(store: Current.store, **attributes)
    admin = AdminUser.create!(attributes)
    admin.store_memberships.create!(store: store, role: :owner)
    admin
  end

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
