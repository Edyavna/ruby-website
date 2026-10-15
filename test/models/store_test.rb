require_relative "../test_helper"

class StoreTest < ActiveSupport::TestCase
  test "domain normalization uniqueness and format are enforced" do
    store = Current.store
    domain = store.store_domains.create!(hostname: " SHOP.Example.Test. ")
    assert_equal "shop.example.test", domain.hostname
    assert_not store.store_domains.build(hostname: "SHOP.EXAMPLE.TEST").valid?
    ["", "https://shop.example.test", "shop.example.test/path", "*.example.test", "127.0.0.1/8"].each do |hostname|
      assert_not store.store_domains.build(hostname: hostname).valid?, hostname
    end
  end

  test "theme only accepts known six digit hex colors" do
    store = Current.store
    [{ "accent" => "red; background:url(x)" }, { "unknown" => "#ffffff" }, nil].each do |theme|
      store.theme_settings = theme
      assert_not store.valid?
    end
    store.theme_settings = { "accent" => "#12aBcD" }
    assert store.valid?
  end

  test "new records without explicit store and request context fail closed" do
    Current.set(store: nil) do
      category = Category.new(name: "No store")
      assert_not category.valid?
      assert category.errors[:store].any?
    end
  end
end
