require_relative "../test_helper"

class ProductQuantityTest < ActionDispatch::IntegrationTest
  setup do
    @product = create_search_product
    AdminUser.create!(email: "quantity@example.com", password: "quantity-test-password")
    get admin_login_path
    token = Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
    post admin_login_path, params: { authenticity_token: token, admin_login: { email: "quantity@example.com", password: "quantity-test-password" } }
    get edit_admin_product_path(@product)
    @headers = { "X-CSRF-Token" => Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"] }
  end

  test "admin can set quantity including zero" do
    assert_equal 1, @product.quantity
    assert_select 'input[name="product[quantity]"][type="number"][value="1"]'
    [7, 0].each do |quantity|
      patch admin_product_path(@product), params: { product: { quantity: quantity } }, headers: @headers
      assert_response :redirect
      assert_equal quantity, @product.reload.quantity
      get product_path(@product)
      assert_select "form[data-cart-add][data-stock=?]", quantity.to_s
    end
  end

  test "admin cannot save negative fractional or missing quantity" do
    [-1, "1.5", "", 100_000].each do |quantity|
      patch admin_product_path(@product), params: { product: { quantity: quantity } }, headers: @headers
      assert_response :unprocessable_entity
      assert_equal 1, @product.reload.quantity
    end
  end
end
