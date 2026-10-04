require_relative "../test_helper"

class ProductBrandValidationTest < ActiveSupport::TestCase
  test "brand is optional and its name is limited" do
    product = create_search_product
    assert product.valid?
    product.brand_name = "x" * 81
    assert_not product.valid?
    assert product.errors[:brand_name].any?
  end

  test "logo requires a name and a supported file type" do
    product = create_search_product
    product.brand_logo.attach(io: StringIO.new("not an image"), filename: "logo.txt", content_type: "text/plain")
    assert_not product.valid?
    assert product.errors[:brand_name].any?
    assert product.errors[:brand_logo].any?
  end

  test "oversized logo is rejected" do
    product = create_search_product(brand_name: "Brand")
    product.brand_logo.attach(io: StringIO.new(File.binread(Rails.root.join("test/fixtures/files/brand-logo.png"))), filename: "large.png", content_type: "image/png")
    product.brand_logo.blob.update!(byte_size: 6.megabytes)
    assert_not product.valid?
    assert product.errors[:brand_logo].any?
  end
end
