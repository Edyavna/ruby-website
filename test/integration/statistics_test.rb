require_relative "../test_helper"

class StatisticsTest < ActionDispatch::IntegrationTest
  setup do
    @product = create_search_product
  end

  test "product openings count repeat visits but retain the anonymous session" do
    assert_difference "ProductView.count", 2 do
      2.times { get product_path(@product) }
    end
    assert_equal 1, ProductView.where(product: @product).distinct.count(:visitor_key)
    get root_path
    assert_equal 2, ProductView.where(product: @product).count
  end

  test "drafts and prefetches do not count" do
    draft = create_search_product(status: :draft)
    assert_no_difference "ProductView.count" do
      get product_path(draft)
      assert_response :not_found
      get product_path(@product), headers: { "Sec-Purpose" => "prefetch" }
      assert_response :success
    end
  end

  test "statistics and menu require an admin" do
    get admin_statistics_path
    assert_redirected_to admin_login_path
    get admin_menu_path
    assert_redirected_to admin_login_path
  end

  test "admin sees filtered statistics and their visits do not count" do
    ProductView.create!(product: @product, visitor_key: "recent", created_at: Time.current)
    ProductView.create!(product: @product, visitor_key: "old", created_at: 45.days.ago)
    AdminUser.create!(email: "stats@example.com", password: "statistics-test-password")
    get admin_login_path
    token = Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
    post admin_login_path, params: { authenticity_token: token, admin_login: { email: "stats@example.com", password: "statistics-test-password" } }
    assert_no_difference "ProductView.count" do
      get product_path(@product)
    end
    get admin_statistics_path(days: 7)
    assert_response :success
    assert_select ".statistics-value", text: "1"
    assert_select '#store-menu a[href=?]', admin_products_path
    assert_select '#store-menu a[href=?]', admin_statistics_path
    get admin_statistics_path(days: 90)
    assert_select ".statistics-value", text: "2"
    ProductLike.create!(product: @product, visitor_key: "liked", created_at: Time.current)
    ProductLike.create!(product: @product, visitor_key: "old-like", created_at: 45.days.ago)
    get admin_statistics_path(days: 7, metric: "likes")
    assert_response :success
    assert_select ".statistics-value", text: "1"
    assert_select '.statistics-metric-trigger span', text: "Лайки по товарам"
    assert_select '.sort-option[name="metric"]', count: 2
    assert_select '.sort-option[value="likes"][aria-checked="true"]', count: 1
    assert_select '.statistics-periods a[href*="metric=likes"]', count: 3
    get admin_statistics_path(days: 90, metric: "likes")
    assert_select ".statistics-value", text: "2"
    get admin_menu_path
    assert_response :success
    assert_select '.store-menu-page .store-menu-footer', count: 0
    assert_select '#store-menu .store-menu-footer', count: 0
  end

  test "favorite syncing is idempotent excludes drafts and removes unliked items" do
    draft = create_search_product(status: :draft)
    get root_path
    token = Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
    headers = { "X-CSRF-Token" => token }
    assert_difference "ProductLike.count", 1 do
      post sync_favorites_path, params: { ids: [@product.id, @product.id, draft.id] }, headers: headers
      assert_response :no_content
    end
    first_like = ProductLike.find_by!(product: @product)
    assert_no_difference "ProductLike.count" do
      post sync_favorites_path, params: { ids: [@product.id] }, headers: headers
      assert_response :no_content
    end
    assert_equal first_like.created_at, first_like.reload.created_at
    assert_difference "ProductLike.count", -1 do
      post sync_favorites_path, params: { ids: [] }, headers: headers
      assert_response :no_content
    end
  end

  test "deleting a product also removes its events" do
    ProductView.create!(product: @product, visitor_key: "visitor", created_at: Time.current)
    assert_difference "ProductView.count", -1 do
      @product.destroy!
    end
  end

  test "detail heart shows real totals and synchronization returns the current count" do
    ProductLike.create!(product: @product, visitor_key: "another-browser", created_at: Time.current)
    get product_path(@product)
    assert_response :success
    assert_select '.product-secondary-actions button[data-favorite-id=?] [data-like-count]', @product.id.to_s, text: "1"
    token = Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
    headers = { "X-CSRF-Token" => token }
    post sync_favorites_path, params: { ids: [@product.id], count_ids: [@product.id] }, headers: headers
    assert_response :success
    assert_equal 2, response.parsed_body["counts"][@product.id.to_s]
    assert_includes response.parsed_body["selected"], @product.id
    post sync_favorites_path, params: { ids: [], count_ids: [@product.id] }, headers: headers
    assert_equal 1, response.parsed_body["counts"][@product.id.to_s]
    assert_empty response.parsed_body["selected"]
  end
end
