require_relative "../../test_helper"

class SimilarProductsTest < ActiveSupport::TestCase
  setup do
    @store = Current.store
    @original = create_search_product(price: 3500, sizes: %w[S M L], color: "Чёрный",
      brand: @store.brands.create!(name: "Studio"),
      quality_category: @store.quality_categories.create!(name: "Как новое"))
    @service = Recommendations::SimilarProducts.new(store: @store, product: @original)
  end

  test "rank combines brand price color size overlap and condition" do
    # 65, 80, 85 and 97.43 points from the example.
    other = candidate(brand: nil)
    expensive = candidate(price: 7000, sizes: %w[M L XL])
    white = candidate(color: "Белый")
    closest = candidate(price: 3200, color: "  чЁРНЫЙ ")
    assert_equal [closest, white, expensive, other], @service.call
    assert_equal [closest, white], @service.call(limit: 2)
  end

  test "condition and partial overlap both affect ranking" do
    no_condition = candidate(quality_category: nil)
    partial = candidate(sizes: %w[M L XL])
    closer = candidate(sizes: %w[M L])
    assert_equal [closer, partial, no_condition], @service.call
  end

  test "only stocked sizes count and unsized stock is eligible" do
    @original.update!(variant_quantities: { "S" => 1, "M" => 0 })
    best = candidate(variant_quantities: { "S" => 1, "L" => 0 }, price: 3400)
    unsized = candidate(variant_quantities: { "_none" => 1 }, price: 3000)
    legacy = candidate(sizes: %w[S M])
    candidate(variant_quantities: { "S" => 0 })
    assert_equal [best, legacy, unsized], @service.call
    assert_equal ["S"], best.available_sizes
    assert_empty unsized.available_sizes
  end

  test "zero prices and missing values give no artificial matches" do
    @original.update!(price: 0, sizes: [], color: nil, brand: nil, quality_category: nil)
    blank = candidate(price: 0, sizes: [], color: nil)
    newer = candidate(price: 500, sizes: [], color: "Red", brand: @store.brands.create!(name: "New"),
      quality_category: @store.quality_categories.create!(name: "New"), created_at: 1.day.from_now)
    assert_equal [newer, blank], @service.call
  end

  test "scope excludes current, unpublished, unavailable and unrelated products" do
    candidate(status: :archived)
    candidate(status: :draft)
    candidate(quantity: 0)
    candidate(category: @store.categories.create!(name: "Other"))
    assert_empty @service.call
    candidate
    other = Store.create!(name: "Other", slug: "other")
    assert_empty Recommendations::SimilarProducts.new(store: other, product: @original).call
  end

  test "limit and ties use creation date then id, without loading attachments per card" do
    products = 10.times.map { candidate(created_at: Time.utc(2025)) }
    products.first.update!(created_at: Time.utc(2026))
    result = @service.call
    assert_equal [products.first] + products.reverse.take(7), result
    assert_no_queries do
      result.each { |p| [p.gallery_attachments, p.available_sizes] }
    end
  end

  private

  def candidate(**options)
    create_search_product({ category: @original.category, price: @original.price,
      brand: @original.brand, quality_category: @original.quality_category,
      color: @original.color, sizes: @original.sizes }.merge(options))
  end
end