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

  test "menu has working sections and favorites is a placeholder" do
    get store_menu_path
    assert_response :success
    assert_select ".store-menu-page a[href=?]", favorites_path
    assert_select ".store-menu-page a[href=?]", archive_path
    assert_select ".store-menu-page a[href=?]", about_path

    get favorites_path
    assert_response :success
    assert_select ".favorites-empty", text: /Скоро вы сможете/
    get about_path
    assert_response :success
    assert_select "h1", text: "О нас"
  end
end
