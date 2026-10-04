require_relative "../test_helper"

class AdminBrandsTest < ActionDispatch::IntegrationTest
  setup do
    @product = create_search_product(brand_name: "Burberry")
    @brand = @product.brand
  end

  test "brand editing requires authentication" do
    get edit_admin_brand_path(@brand)
    assert_redirected_to admin_login_path
    get admin_login_path
    token = Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
    assert_no_difference("Brand.count") do
      post admin_brands_path, params: { brand: { name: "Private brand" } }, headers: { "X-CSRF-Token" => token, "Accept" => "application/json" }
    end
    assert_redirected_to admin_login_path
  end

  test "create from modal persists independent brand data and editor exposes preview" do
    sign_in
    assert_difference("Brand.count", 1) do
      post admin_brands_path, params: { brand: { name: "  C.P. Company  ", description: "Italian sportswear", logo: fixture_file_upload("brand-logo.png", "image/png") } }, headers: json_headers
    end
    assert_response :created
    data = response.parsed_body
    brand = Brand.find(data.fetch("id"))
    assert_equal "C.P. Company", brand.name
    assert_equal "Italian sportswear", brand.description
    assert brand.logo.attached?
    assert_equal edit_admin_brand_path(brand), data["edit_url"]
    assert data["logo_url"].present?
    @product.update!(brand: brand)
    get edit_admin_product_path(@product)
    assert_response :success
    assert_select '[data-brand-description]', text: "Italian sportswear"
    assert_select '[data-brand-preview-image][src]'
    assert_select '[data-brand-page-link][href=?]', edit_admin_brand_path(brand, return_product_id: @product.id)
    assert_select '.brand-selection-actions [data-open-brand-editor] span', text: "Добавить бренд"
    assert_select 'input[name="product[brand_logo]"]', count: 0
    assert_select '.admin-brand-preview', count: 0
    assert_select 'form form', count: 0
  end

  test "rename updates all products while empty upload preserves logo and rejected changes preserve stored data" do
    sign_in
    @brand.logo.attach(io: StringIO.new(File.binread(Rails.root.join("test/fixtures/files/brand-logo.png"))), filename: "logo.png", content_type: "image/png")
    blob_id = @brand.logo.blob_id
    patch admin_brand_path(@brand), params: { brand: { name: "New name", description: "Updated", logo: "" } }, headers: json_headers
    assert_response :success
    assert_equal "New name", @product.reload.brand_name
    assert_equal blob_id, @brand.reload.logo.blob_id
    patch admin_brand_path(@brand), params: { brand: { name: "", description: "Invalid", remove_logo: "1" } }, headers: json_headers
    assert_response :unprocessable_entity
    assert response.parsed_body["errors"].any?
    assert_equal "New name", @brand.reload.name
    assert_equal "Updated", @brand.description
    assert_equal blob_id, @brand.logo.blob_id
    patch admin_brand_path(@brand), params: { brand: { remove_logo: "1" } }, headers: json_headers
    assert_response :success
    assert_not @brand.reload.logo.attached?
  end

  test "invalid logo and duplicate names cannot be saved" do
    sign_in
    assert_no_difference("Brand.count") do
      post admin_brands_path, params: { brand: { name: "BURBERRY" } }, headers: json_headers
      assert_response :unprocessable_entity
      post admin_brands_path, params: { brand: { name: "Invalid image", logo: Rack::Test::UploadedFile.new(StringIO.new("not an image"), "text/plain", original_filename: "logo.txt") } }, headers: json_headers
      assert_response :unprocessable_entity
    end
  end

  test "deleting a brand detaches products and legacy logos without deleting products" do
    sign_in
    @product.brand_logo.attach(io: StringIO.new(File.binread(Rails.root.join("test/fixtures/files/brand-logo.png"))), filename: "logo.png", content_type: "image/png")
    assert_difference("Brand.count", -1) do
      assert_no_difference("Product.count") do
        delete admin_brand_path(@brand), headers: json_headers
      end
    end
    assert_response :success
    assert_nil @product.reload.brand_id
    assert_nil @product.brand_name
    assert_not @product.brand_logo.attached?
    assert @product.valid?
    get edit_admin_product_path(@product)
    assert_response :success
    assert_select '[data-brand-page-link][hidden]'
  end

  test "choosing no brand removes the product association while preserving the shared brand logo" do
    sign_in
    @product.brand_logo.attach(io: StringIO.new(File.binread(Rails.root.join("test/fixtures/files/brand-logo.png"))), filename: "logo.png", content_type: "image/png")
    patch admin_product_path(@product), params: { product: { brand_id: "" } }, headers: { "X-CSRF-Token" => @csrf_token }
    assert_response :redirect
    assert_nil @product.reload.brand_id
    assert_nil @product.brand_name
    assert_not @product.brand_logo.attached?
    assert @brand.reload.logo.attached?
  end

  test "brand editor returns to the originating product after back save and delete" do
    sign_in
    context = { return_product_id: @product.id, q: "Burberry" }
    target = edit_admin_product_path(@product, q: "Burberry")
    get edit_admin_brand_path(@brand), params: context
    assert_select '.back-link[href=?]', target, text: "← Назад к товару"
    assert_select 'input[name="return_product_id"][value=?]', @product.id.to_s
    patch admin_brand_path(@brand), params: context.merge(brand: { description: "Saved" }), headers: { "X-CSRF-Token" => @csrf_token }
    assert_redirected_to target
    delete admin_brand_path(@brand), params: context, headers: { "X-CSRF-Token" => @csrf_token }
    assert_redirected_to target
    get new_admin_brand_path, params: { return_product_id: "new" }
    assert_select '.back-link[href=?]', new_admin_product_path
  end

  private

  def sign_in
    AdminUser.create!(email: "brand-editor@example.com", password: "brand-editor-test")
    get admin_login_path
    token = Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
    post admin_login_path, params: { authenticity_token: token, admin_login: { email: "brand-editor@example.com", password: "brand-editor-test" } }
    assert_redirected_to admin_root_path
    get edit_admin_product_path(@product)
    @csrf_token = Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
  end

  def json_headers
    { "Accept" => "application/json", "X-CSRF-Token" => @csrf_token }
  end
end
