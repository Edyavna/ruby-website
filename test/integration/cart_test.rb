require_relative "../test_helper"

class CartIntegrationTest < ActionDispatch::IntegrationTest
  setup do
    @product = create_search_product(price: 1234.50, quantity: 5)
    @archived = create_search_product(name: "Архив", status: :archived)
    @draft = create_search_product(name: "Черновик", status: :draft)
    @previous_contact = ENV["STORE_TELEGRAM_USERNAME"]
    Current.store.update!(telegram_username: "test_seller")
  end

  teardown do
    ENV["STORE_TELEGRAM_USERNAME"] = @previous_contact
  end

  test "storefront navigation and cart page render" do
    get cart_path
    assert_response :success
    assert_select ".tab-bar a", count: 5
    assert_select '.tab-bar a[aria-current="page"]', text: /Корзина/
    assert_select '[data-cart-page]'
    assert_select '[data-cart-status]', text: ""
    get store_menu_path
    assert_response :success
    assert_select ".catalog-menu-links a", text: @product.category.name
    assert_select ".store-menu-page .store-menu-links"
    assert_select '.tab-bar a[href=?][aria-current="page"]', store_menu_path
    assert_select '#catalog-menu', count: 0
    assert_select '[data-open-catalog]', count: 0
    get product_path(@product)
    assert_select '.tab-bar a[aria-current="page"]', count: 0
    assert_select 'form[data-cart-add] input[type="radio"][name="size"][value="S"][required]'
    assert_select 'form[data-cart-add] select', count: 0
    get archived_product_path(@archived)
    assert_select '.tab-bar a[aria-current="page"]', count: 0
    assert_select 'form[data-cart-add]', count: 0
  end

  test "items expose current published data only" do
    get cart_items_path, params: { ids: [@product.id, @archived.id, @draft.id] }
    assert_response :success
    assert_equal [@product.id.to_s], response.parsed_body.map { |item| item["id"] }
    assert_equal "1234.5", response.parsed_body.first["price"]
    assert_equal "no-store", response.headers["Cache-Control"]
  end

  test "checkout builds seller draft using server prices quantities sizes and links" do
    prepare_csrf
    @product.update!(price: 1500.25, name: "Футболка A+B & 100% #1")
    post cart_checkout_path, params: { items: [{ id: @product.id, size: "S", quantity: 2, price: 1 }] }, headers: @headers, as: :json
    assert_response :success
    url = URI.parse(response.parsed_body["url"])
    assert_equal "t.me", url.host
    assert_equal "/test_seller", url.path
    assert_not_includes url.query, "+"
    assert_includes url.query, "%20"
    assert_includes url.query, "%2B"
    # Decode percent escapes without treating '+' as a space, like Telegram.
    telegram_text = URI::DEFAULT_PARSER.unescape(url.query.delete_prefix("text="))
    text = Rack::Utils.parse_nested_query(url.query)["text"]
    assert_equal text, telegram_text
    assert_includes telegram_text, "Здравствуйте! Хочу заказать"
    assert_includes telegram_text, "\n\n1. #{@product.name}"
    assert_includes text, @product.name
    assert_includes text, "Размер: S"
    assert_includes text, "2 шт."
    assert_includes text, "3 000,5"
    assert_includes text, product_url(@product)
  end

  test "checkout rejects unavailable items sizes quantities and malformed rows" do
    prepare_csrf
    [
      [{ id: @archived.id, size: "S", quantity: 1 }],
      [{ id: @draft.id, size: "S", quantity: 1 }],
      [{ id: @product.id, size: "XL", quantity: 1 }],
      [{ id: @product.id, size: "S", quantity: 0 }],
      [{ id: @product.id, size: "S", quantity: 100 }],
      ["bad row"], [], "bad cart"
    ].each do |items|
      post cart_checkout_path, params: { items: items }, headers: @headers, as: :json
      assert_response :unprocessable_entity
      assert response.parsed_body["error"].present?
    end
  end

  test "checkout rejects missing contact and supports products without sizes" do
    prepare_csrf
    @product.update!(sizes: [])
    payload = { items: [{ id: @product.id, size: "", quantity: 1 }] }
    post cart_checkout_path, params: payload, headers: @headers, as: :json
    assert_response :success
    Store.find_by!(slug: "main").update!(telegram_username: nil)
    post cart_checkout_path, params: payload, headers: @headers, as: :json
    assert_response :unprocessable_entity
  end

  test "stock is exposed and checkout totals all sizes and duplicate rows" do
    prepare_csrf
    @product.update!(quantity: 2)
    get cart_items_path, params: { ids: [@product.id] }
    assert_equal 2, response.parsed_body.first["quantity"]
    ["M", "S"].each do |second_size|
      post cart_checkout_path, params: { items: [
        { id: @product.id, size: "S", quantity: 2 },
        { id: @product.id, size: second_size, quantity: 1 }
      ] }, headers: @headers, as: :json
      assert_response :unprocessable_entity
      assert_includes response.parsed_body["error"], "в наличии 2"
    end
    @product.update!(quantity: 0)
    post cart_checkout_path, params: { items: [{ id: @product.id, size: "S", quantity: 1 }] }, headers: @headers, as: :json
    assert_response :unprocessable_entity
    get product_path(@product)
    assert_select 'form[data-cart-add][data-stock="0"]'
  end

  private

  def prepare_csrf
    get cart_path
    @headers = { "X-CSRF-Token" => Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"] }
  end
end
