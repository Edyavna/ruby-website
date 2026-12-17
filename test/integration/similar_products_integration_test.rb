require_relative "../test_helper"

class SimilarProductsIntegrationTest < ActionDispatch::IntegrationTest
  setup do
    @main = Current.store
    @source = create_search_product
    @second = Store.create!(slug: "second", name: "Second")
    @second.store_domains.create!(hostname: "second.localhost")
    category = @second.categories.create!(name: @source.category.name)
    @other = @second.products.create!(category: category, name: "Other", price: 2500, status: :published)
    @related = @second.products.create!(category: category, name: "Related", price: 2500,
      status: :published, variant_quantities: { "M" => 1, "XL" => 0 })
  end

  test "no section without matches or when viewing an archived item" do
    get product_path(@source)
    assert_response :success
    assert_select ".similar-products", count: 0

    @source.archived!
    create_search_product
    get archived_product_path(@source)
    assert_response :success
    assert_select ".similar-products", count: 0
  end

  test "main recommendations use the same favorite cards, lazy images and no foreign items" do
    match = create_search_product
    match.images.attach(fixture_file_upload("brand-logo.png", "image/png"))
    get product_path(@source)
    assert_response :success
    assert_select ".similar-products" do
      assert_select "h2", text: "Похожие товары"
      assert_select ".product-card", count: 1
      assert_select "a[href=?]", product_path(match), count: 2
      assert_select "button[data-favorite-id=?]", match.id.to_s
      assert_select "img[loading=lazy]"
      assert_select "[data-catalog-product]", count: 0
    end
  end

  test "dedicated and shared addresses preserve filters through second store links" do
    create_search_product
    filters = { "page" => "2", "q" => "coat", "sizes" => ["M"] }
    { "second.localhost" => "", "draw.fxtun.ru" => "/s/second" }.each do |host, base|
      host! host
      get "#{base}/products/#{@other.id}", params: { catalog: filters.merge("injected" => "discard") }
      assert_response :success
      assert_select ".similar-products .product-card", count: 1
      assert_select ".similar-products .product-meta", text: "M"
      assert_select ".similar-products .product-card-photo a[aria-label=?]", @related.name
      link = css_select(".similar-products a").first["href"]
      assert_equal "#{base}/products/#{@related.id}", URI.parse(link).path
      assert_equal({ "catalog" => filters }, Rack::Utils.parse_nested_query(URI.parse(link).query))
      get link
      assert_response :success
      back = URI.parse(css_select("[data-catalog-back]").first["href"])
      assert_equal base, back.path.delete_suffix("/")
      assert_equal filters, Rack::Utils.parse_nested_query(back.query)
    end
  end

  test "new shops without an installed frontend use the shared templates" do
    store = Store.create!(slug: "new-shop", name: "New")
    category = store.categories.create!(name: "Shirts")
    first, second = %w[One Two].map do |name|
      store.products.create!(category: category, name: name, price: 1, status: :published)
    end
    host! "draw.fxtun.ru"
    get "/s/new-shop/products/#{first.id}"
    assert_response :success
    assert_select ".similar-products a[href=?]", "/s/new-shop/products/#{second.id}", count: 2
  end
end