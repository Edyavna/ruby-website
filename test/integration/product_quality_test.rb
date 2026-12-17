require_relative "../test_helper"

class ProductQualityTest < ActionDispatch::IntegrationTest
  setup do
    QualityCategory::DEFAULT_NAMES.each_with_index do |name, position|
      Current.store.quality_categories.create!(name: name, position: position)
    end
    @product = create_search_product
    create_admin(email: "quality@example.com", password: "quality-test-password")
    get admin_login_path
    token = Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
    post admin_login_path, params: { authenticity_token: token, admin_login: { email: "quality@example.com", password: "quality-test-password" } }
    get edit_admin_product_path(@product)
    @headers = { "X-CSRF-Token" => Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"] }
  end

  test "editor offers defaults and saves the selected condition" do
    QualityCategory::DEFAULT_NAMES.each do |name|
      assert_select 'select[name="product[quality_category_id]"] option', text: name
    end
    quality = QualityCategory.find_by!(name: "Отличное состояние")
    patch admin_product_path(@product), params: { product: { quality_category_id: quality.id } }, headers: @headers
    assert_response :redirect
    assert_equal quality, @product.reload.quality_category
    get product_path(@product)
    assert_select '.detail-condition', text: quality.name
  end

  test "custom conditions are reusable without duplicates" do
    assert_difference "QualityCategory.count", 1 do
      patch admin_product_path(@product), params: { product: { new_quality_category_name: "  Новое   с биркой  " } }, headers: @headers
      assert_response :redirect
    end
    quality = @product.reload.quality_category
    assert_equal "Новое с биркой", quality.name
    assert_no_difference "QualityCategory.count" do
      patch admin_product_path(@product), params: { product: { new_quality_category_name: "новое с биркой" } }, headers: @headers
      assert_response :redirect
    end
    assert_equal quality.id, @product.reload.quality_category_id
    get new_admin_product_path
    assert_select 'select[name="product[quality_category_id]"] option', text: quality.name
  end

  test "invalid data neither crashes nor creates stray conditions" do
    assert_no_difference "QualityCategory.count" do
      patch admin_product_path(@product), params: { product: { name: "", new_quality_category_name: "Несохранённое состояние" } }, headers: @headers
      assert_response :unprocessable_entity
    end
    patch admin_product_path(@product), params: { product: { quality_category_id: 99999999 } }, headers: @headers
    assert_response :not_found
    patch admin_product_path(@product), params: { product: { new_quality_category_name: "x" * 81 } }, headers: @headers
    assert_response :unprocessable_entity
  end
end
