require_relative "../test_helper"

class ProductSearchTest < ActiveSupport::TestCase
  setup do
    @product = create_search_product
    @other = create_search_product(name: "Рубашка Relaxed", color: "Шалфей", description: "Лён", price: 6400)
  end

  test "searches all searchable fields with case insensitive partial words" do
    %w[ESSENT молоч хлоп поисковая].each do |query|
      assert_includes Product.search(query), @product
    end
    assert_equal [@product], Product.search("essential молоч хлоп").to_a
  end

  test "treats е and ё equally and normalizes whitespace" do
    assert_includes Product.search("  ЛЁН  \n relaxed "), @other
    assert_includes Product.search("лен"), @other
  end

  test "every term must match while status filtering stays independent" do
    draft = create_search_product(name: "Футболка draft-only", status: :draft)
    archived = create_search_product(name: "Футболка archive-only", status: :archived)
    assert_empty Product.search("Essential Шалфей")
    assert_includes Product.search("футболка"), draft
    assert_includes Product.search("футболка"), archived
    refute_includes Product.visible.search("футболка"), draft
    refute_includes Product.visible.search("футболка"), archived
  end

  test "wildcards backslashes and quotes are literal input" do
    literal = create_search_product(name: "Limited 100%_\\ edition")
    %w[% _ \\].each do |query|
      assert_equal [literal], Product.search(query).to_a
    end
    assert_empty Product.search("' OR 1=1 --")
  end

  test "blank malformed and long queries are handled safely" do
    [nil, "", "   ", ["Essential"], { q: "Essential" }].each do |query|
      assert_equal Product.count, Product.search(query).count
    end
    assert_equal 200, Product.normalize_search_query("a" * 300).length
  end

  test "search composes with size category price and sorting" do
    results = Product.visible.search("поисковая").in_category(@product.category_id)
      .with_size("S").under_price(5000).reorder(price: :asc)
    assert_equal [@product], results.to_a
  end
end
