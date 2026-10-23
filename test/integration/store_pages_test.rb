require_relative "../test_helper"

class StorePagesTest < ActionDispatch::IntegrationTest
  setup do
    @published = create_search_product(name: "Current collection item")
    @archived = create_search_product(name: "Past collection item", status: :archived)
    @draft = create_search_product(name: "Private draft item", status: :draft)
  end

  test "archive exposes archived items while the collection remains published only" do
    get archive_path
    assert_response :success
    assert_select ".archive-grid .product-card h2", text: @archived.name
    assert_select ".archive-grid .product-card h2", text: @published.name, count: 0
    assert_select ".archive-grid .product-card h2", text: @draft.name, count: 0

    get root_path
    assert_select ".product-card h3", text: @published.name
    assert_select ".product-card h3", text: @archived.name, count: 0
  end

  test "archived details are readable without a purchase action" do
    get archived_product_path(@archived)
    assert_response :success
    assert_select ".detail h1", text: @archived.name
    assert_select ".purchase-panel", text: /Эта вещь больше не в продаже/
    assert_select '.purchase-panel a[href^="https://t.me/"]', count: 0
    assert_select ".back-link[href=?]", archive_path
  end

  test "archive cannot reveal drafts or currently published items" do
    [@draft, @published].each do |product|
      get archived_product_path(product)
      assert_response :not_found
    end
    get product_path(@archived)
    assert_response :not_found
  end

  test "catalog menu lists categories and tab bar opens existing sections" do
    get store_menu_path
    assert_response :success
    assert_select ".store-menu-page .catalog-menu-links a[href=?]", root_path(category_id: @published.category_id, anchor: "catalog-title")
    assert_select ".tab-bar a[href=?]", favorites_path
    assert_select ".store-menu-page a[href=?]", archive_path
    assert_select ".tab-bar a[href=?]", about_path

    get favorites_path
    assert_response :success
    assert_select "[data-favorites-content] .favorites-empty", count: 0
    assert_select "template[data-favorites-empty] .favorites-empty", text: /Нажмите сердечко/
    assert_select "[data-favorites-message]", text: ""
    get about_path
    assert_response :success
    assert_select "h1", text: "О нас"
  end

  test "favorites returns saved public items without exposing drafts" do
    get favorites_path, params: { fragment: "1", ids: [@published.id, @draft.id, @archived.id, @published.id] }
    assert_response :success
    assert_select ".product-card", count: 2
    assert_select ".product-card h3", text: @published.name
    assert_select ".product-card h3", text: @archived.name
    assert_select ".product-card h3", text: @draft.name, count: 0
    assert_select ".archive-label", text: "В архиве"
    assert_select "button[data-favorite-id]", count: 2
    assert_select "a button", count: 0
  end

  test "catalog hearts are buttons outside product links" do
    get root_path
    assert_response :success
    assert_select "button[data-favorite-id=?]", @published.id.to_s
    assert_select "a button", count: 0
    assert_select ".card-arrow", count: 0
  end

  test "admin entry appears on the storefront but not on the login page" do
    get root_path
    assert_select '.site-footer a[data-admin-entry][href=?]', admin_login_path
    get admin_login_path
    assert_response :success
    assert_select '.site-footer a[href=?]', admin_login_path, count: 0
    assert_select '.auth-form input[type="password"]', count: 1
  end
end
