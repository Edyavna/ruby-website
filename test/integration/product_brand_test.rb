require_relative "../test_helper"

class ProductBrandTest < ActionDispatch::IntegrationTest
  setup do
    @product = create_search_product(brand_name: "Burberry")
  end

  test "brand appears on storefront and detail without requiring a logo" do
    get root_path
    assert_response :success
    assert_select ".product-meta", text: "S / M · Burberry"
    get product_path(@product)
    assert_response :success
    assert_select ".detail-brand .brand-name", text: "Burberry"
    assert_select ".detail-brand img", count: 0
    get root_path, params: { q: "Burberry" }
    assert_select ".product-card h3", text: @product.name
  end

  test "admin can upload preserve replace and remove the brand logo" do
    sign_in
    get edit_admin_product_path(@product)
    assert_select 'select[name="product[brand_id]"] option[selected][value=?]', @product.brand_id.to_s, text: "Burberry"
    assert_select 'dialog[data-brand-editor] input[type="file"][name="brand[logo]"]'
    assert_select '.admin-brand-preview', count: 0
    token = Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
    headers = { "X-CSRF-Token" => token }
    patch admin_product_path(@product), params: { product: { brand_name: "  Burberry  ", brand_logo: fixture_file_upload("brand-logo.png", "image/png") } }, headers: headers
    assert_response :redirect
    assert_equal "Burberry", @product.reload.brand_name
    assert @product.brand_logo.attached?
    original_blob = @product.brand_logo.blob_id
    patch admin_product_path(@product), params: { product: { brand_name: "Burberry", brand_logo: "", price: 3500 } }, headers: headers
    assert_equal original_blob, @product.reload.brand_logo.blob_id
    get product_path(@product)
    assert_select ".detail-brand .brand-logo-frame img", count: 1
    patch admin_product_path(@product), params: { product: { brand_logo: fixture_file_upload("brand-logo.png", "image/png") } }, headers: headers
    assert_not_equal original_blob, @product.reload.brand_logo.blob_id
    delete delete_brand_logo_admin_product_path(@product), headers: headers
    assert_response :redirect
    assert_not @product.reload.brand_logo.attached?
    assert_equal "Burberry", @product.brand_name
  end

  test "logo deletion requires authentication" do
    get admin_login_path
    token = Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
    delete delete_brand_logo_admin_product_path(@product), headers: { "X-CSRF-Token" => token }
    assert_redirected_to admin_login_path
  end

  test "selecting an existing brand reuses its logo for another product" do
    @product.brand_logo.attach(io: StringIO.new(File.binread(Rails.root.join("test/fixtures/files/brand-logo.png"))), filename: "brand.png", content_type: "image/png")
    brand = @product.reload.brand
    assert brand.logo.attached?
    other = create_search_product(name: "Another item")
    sign_in
    get edit_admin_product_path(other)
    assert_select 'select[name="product[brand_id]"] option[value=?][data-logo-url]', brand.id.to_s
    token = Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
    patch admin_product_path(other), params: { product: { brand_id: brand.id, brand_name: "", brand_logo: "" } }, headers: { "X-CSRF-Token" => token }
    assert_response :redirect
    assert_equal brand.id, other.reload.brand_id
    assert_equal brand.logo.blob_id, other.display_brand_logo.blob_id
    assert_equal "Burberry", other.brand_name
    get product_path(other)
    assert_select '.detail-brand img', count: 1
    assert_select '.detail-brand .brand-name', text: "Burberry"
  end

  private

  def sign_in
    AdminUser.create!(email: "brand@example.com", password: "brand-test-password")
    get admin_login_path
    token = Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
    post admin_login_path, params: { authenticity_token: token, admin_login: { email: "brand@example.com", password: "brand-test-password" } }
  end
end
