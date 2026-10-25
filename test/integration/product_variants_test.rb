require_relative "../test_helper"

class ProductVariantsTest < ActionDispatch::IntegrationTest
  setup do
    @product = create_search_product(name: "Variants", quantity: 4)
    @product.update!(variant_quantities: { "S" => "1", "M" => "3", "L" => "0" })
    Current.store.update!(telegram_username: "test_seller")
  end

  test "stocks derive totals and reject invalid quantities without changing data" do
    assert_equal 4, @product.reload.quantity
    assert_equal({ "S" => 1, "M" => 3, "L" => 0 }, @product.size_stock)
    assert_equal %w[S M L], @product.sizes
    [{ "S" => "-1" }, { "S" => "1.2" }, { "S" => "100000" }, {}, { "_none" => "1", "M" => "2" }].each do |values|
      assert_not @product.update(variant_quantities: values)
      assert_equal 4, @product.reload.quantity
    end
  end

  test "size filtering excludes exhausted variants and page exposes stocks" do
    get root_path, params: { sizes: ["L"] }
    assert_select '.product-card h3', text: "Variants", count: 0
    get root_path, params: { sizes: ["M"] }
    assert_select '.product-card h3', text: "Variants", count: 1
    get product_path(@product)
    assert_select 'input[name="size"][value="L"][disabled]', count: 1
    assert_select '[data-product-stock-state]', count: 1
    get cart_items_path, params: { ids: [@product.id] }
    assert_equal({ "S" => 1, "M" => 3, "L" => 0 }, response.parsed_body.first["size_stock"])
  end

  test "checkout checks each size and totals duplicate rows of that size" do
    get cart_path
    token = Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
    headers = { "X-CSRF-Token" => token }
    post cart_checkout_path, params: { items: [
      { id: @product.id, size: "S", quantity: 1 },
      { id: @product.id, size: "M", quantity: 3 }
    ] }, headers: headers, as: :json
    assert_response :success
    [[{ id: @product.id, size: "S", quantity: 2 }],
      [{ id: @product.id, size: "L", quantity: 1 }],
      [{ id: @product.id, size: "S", quantity: 1 }, { id: @product.id, size: "S", quantity: 1 }]].each do |rows|
      post cart_checkout_path, params: { items: rows }, headers: headers, as: :json
      assert_response :unprocessable_entity
    end
  end

  test "admin saves distribution removes variants and supports no size" do
    create_admin(email: "variants@example.com", password: "variants-password")
    get admin_login_path
    token = Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
    post admin_login_path, params: { authenticity_token: token, admin_login: { email: "variants@example.com", password: "variants-password" } }
    get edit_admin_product_path(@product)
    assert_select 'input[name="product[variant_quantities][M]"][value="3"]'
    token = Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
    patch admin_product_path(@product), params: { product: { variant_quantities: { "S" => "", "M" => "2", "L" => "0" } } }, headers: { "X-CSRF-Token" => token }
    assert_response :redirect
    assert_equal({ "M" => 2, "L" => 0 }, @product.reload.size_stock)
    assert_equal 2, @product.quantity
    patch admin_product_path(@product), params: { product: { variant_quantities: { "_none" => "5" } } }, headers: { "X-CSRF-Token" => token }
    assert_response :redirect
    assert_equal({ "" => 5 }, @product.reload.size_stock)
    assert_empty @product.sizes
    post admin_products_path, params: { product: {
      name: "New size stock", price: 100, category_id: @product.category_id,
      variant_quantities: { "_none" => "", "S" => "1", "M" => "3" },
      new_variant_size: "42", new_variant_quantity: "2"
    } }, headers: { "X-CSRF-Token" => token }
    assert_response :redirect
    created = Product.find_by!(name: "New size stock")
    assert_equal({ "S" => 1, "M" => 3, "42" => 2 }, created.size_stock)
    assert_equal 6, created.quantity
  end
end
