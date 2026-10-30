require_relative "../test_helper"

class CatalogPaginationTest < ActionDispatch::IntegrationTest
  setup do
    @products = 50.times.map do |index|
      create_search_product(name: "Pagination #{index}", price: 100, sizes: ["S"], color: "Белый")
    end
    create_search_product(name: "Other", price: 200)
    create_search_product(name: "Pagination draft", status: :draft)
  end

  test "pages contain distinct products in a stable order for every sort" do
    %w[new price_asc price_desc].each do |sort|
      ids = []
      [24, 24, 2].each_with_index do |count, index|
        get root_path, params: { q: "Pagination", sort: sort, page: index + 1 }
        assert_response :success
        assert_select ".product-grid > .product-card", count: count
        assert_select "[data-result-count]", text: "50 товаров"
        assert_select '.catalog-pagination [aria-current="page"]', text: (index + 1).to_s
        ids.concat(document.css(".product-grid [data-favorite-card]").map { |card| card["data-favorite-card"].to_i })
      end
      assert_equal @products.map(&:id).reverse, ids
    end
  end

  test "pagination retains filters while controls reset the page and product return retains it" do
    filters = { q: "Pagination", sizes: ["S"], colors: ["Белый"], min_price: "100", max_price: "100", sort: "price_asc" }
    get root_path, params: filters.merge(page: 2)
    next_link = document.at_css('.catalog-pagination a[rel="next"]')["href"]
    uri = URI.parse(next_link)
    assert_equal "catalog-title", uri.fragment
    assert_equal filters.stringify_keys.merge("page" => "3"), Rack::Utils.parse_nested_query(uri.query)
    assert_select '.catalog-search input[name="page"]', count: 0
    assert_select '.filter-form input[name="page"]', count: 0
    assert_select '.sort-form input[name="page"]', count: 0
    category_link = document.at_css(".category-tabs a")["href"]
    assert_not_includes category_link, "page="
    get document.at_css(".product-card-link")["href"]
    assert_response :success
    back = document.at_css("[data-catalog-back]")["href"]
    assert_equal filters.stringify_keys.merge("page" => "2"), Rack::Utils.parse_nested_query(URI.parse(back).query)
  end

  test "invalid pages are bounded and empty results have no pagination" do
    ["0", "-2", "oops", { bad: "2" }].each do |page|
      get root_path, params: { q: "Pagination", page: page }
      assert_response :success
      assert_select '.catalog-pagination [aria-current="page"]', text: "1"
    end
    get root_path, params: { q: "Pagination", page: "999999" }
    assert_select ".product-grid > .product-card", count: 2
    assert_select '.catalog-pagination [aria-current="page"]', text: "3"
    get root_path, params: { q: "doesnotexist", page: 2 }
    assert_response :success
    assert_select ".catalog-pagination", count: 0
    assert_select "[data-result-count]", text: "0 товаров"
  end

  test "second storefront paginates only its own products" do
    second = Store.create!(name: "Second", slug: "second")
    second.store_domains.create!(hostname: "second.example.com")
    category = second.categories.create!(name: "Second category")
    25.times do |index|
      second.products.create!(name: "Second #{index}", category: category, price: 100, sizes: ["S"], status: :published)
    end
    host! "second.example.com"
    get root_path, params: { page: 2 }
    assert_response :success
    assert_select ".product-grid > .product-card", count: 1
    assert_select "[data-result-count]", text: "25 товаров"
    assert_select '.catalog-pagination [aria-current="page"]', text: "2"
    assert document.css(".product-card h3").all? { |title| title.text.start_with?("Second") }
  end

  private

  def document
    Nokogiri::HTML(response.body)
  end
end
