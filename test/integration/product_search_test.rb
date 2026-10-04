require_relative "../test_helper"

class ProductSearchIntegrationTest < ActionDispatch::IntegrationTest
  setup do
    @product = create_search_product
    @draft = create_search_product(name: "Draft-only Search Item", description: "Черновик", status: :draft)
    @archived = create_search_product(name: "Archive-only Search Item", description: "Архив", status: :archived)
  end

  test "catalog search renders a working GET form and only published matches" do
    get root_path, params: { q: "Essential" }
    assert_response :success
    assert_select 'form[role="search"][method="get"] input[name="q"][value="Essential"]'
    assert_select ".product-card h3", text: @product.name
    get root_path, params: { q: "Draft-only" }
    assert_select ".product-card", count: 0
    assert_select ".empty-state h3", text: "Ничего не найдено"
    assert_select 'input[type="search"]', count: 1
    get root_path, params: { q: "Archive-only" }
    assert_select ".product-card", count: 0
  end

  test "catalog preserves search through filtering sorting categories and product return" do
    query = { q: "Essential", category_id: @product.category_id.to_s, size: "S", max_price: "5000", sort: "price_desc" }
    get root_path, params: query
    assert_response :success
    assert_select '.filter-form input[name="q"][value="Essential"]'
    assert_select '.sort-form input[name="q"][value="Essential"]'
    document = Nokogiri::HTML(response.body)
    document.css(".category-tabs a").each do |link|
      assert_equal "Essential", Rack::Utils.parse_nested_query(URI.parse(link["href"]).query)["q"]
    end
    get document.at_css(".product-card-link")["href"]
    assert_response :success
    back = Nokogiri::HTML(response.body).at_css("[data-catalog-back]")["href"]
    assert_equal query.transform_keys(&:to_s), Rack::Utils.parse_nested_query(URI.parse(back).query)
  end

  test "clearing search retains catalog filters and zero results remain searchable" do
    get root_path, params: { q: "not-found", size: "M", sort: "price_asc" }
    assert_response :success
    clear = Nokogiri::HTML(response.body).at_css(".search-clear")["href"]
    assert_equal({ "size" => "M", "sort" => "price_asc" }, Rack::Utils.parse_nested_query(URI.parse(clear).query))
    get clear
    assert_select ".product-card h3", text: @product.name
  end

  test "query HTML is escaped and malformed parameters do not fail" do
    get root_path, params: { q: '<script>alert("x")</script>' }
    assert_response :success
    assert_select ".empty-state script", count: 0
    get root_path, params: { q: ["Essential"] }
    assert_response :success
  end

  test "admin search requires authentication" do
    get admin_products_path, params: { q: "draft" }
    assert_redirected_to admin_login_path
  end

  test "admin searches drafts archives and description and renders no result state" do
    sign_in_admin
    { "Draft-only" => @draft, "Archive-only" => @archived, "хлоп" => @product }.each do |query, product|
      get admin_products_path, params: { q: query }
      assert_response :success
      assert_select ".admin-product-cell strong", text: product.name
      assert_select ".admin-product-cell", count: 1
    end
    get admin_products_path, params: { q: "not-found" }
    assert_select ".empty-state h3", text: "Товары не найдены"
    assert_select 'input[type="search"]', count: 1
  end

  test "admin search survives edit and publication actions" do
    sign_in_admin
    get edit_admin_product_path(@draft), params: { q: "Draft-only" }
    assert_response :success
    assert_select '.admin-form input[name="q"][value="Draft-only"]'
    csrf_headers = { "X-CSRF-Token" => Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"] }
    patch admin_product_path(@draft), params: { q: "Draft-only", product: { price: 3500 } }, headers: csrf_headers
    assert_redirected_to admin_products_path(q: "Draft-only")
    patch publish_admin_product_path(@draft), params: { q: "Draft-only" }, headers: csrf_headers
    assert_redirected_to admin_products_path(q: "Draft-only")
    patch archive_admin_product_path(@draft), params: { q: "Draft-only" }, headers: csrf_headers
    assert_redirected_to admin_products_path(q: "Draft-only")
    follow_redirect!
    assert_select ".admin-product-cell strong", text: @draft.name
  end

  private

  def sign_in_admin
    AdminUser.create!(email: "search-test@example.com", password: "search-test-password")
    get admin_login_path
    csrf_token = Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
    post admin_login_path, params: { authenticity_token: csrf_token, admin_login: { email: "search-test@example.com", password: "search-test-password" } }
    assert_response :redirect
  end
end
