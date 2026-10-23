require_relative "../test_helper"

class ImageDeliveryTest < ActionDispatch::IntegrationTest
  setup do
    @blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new(File.binread(Rails.root.join("test/fixtures/files/brand-logo.png"))),
      filename: "photo.png", content_type: "image/png"
    )
  end

  teardown { @blob&.purge }

  test "photos use a stable cacheable URL without an expiring redirect" do
    path = rails_blob_path(@blob, only_path: true)
    assert_includes path, "/blobs/proxy/"
    get path
    assert_response :success
    assert_equal "image/png", response.media_type
    assert_nil response.headers["Location"]
    assert_includes response.headers["Cache-Control"], "public"
    assert_match(/max-age=[1-9]\d+/, response.headers["Cache-Control"])
    assert_equal @blob.download, response.body
    etag = response.headers["ETag"]
    assert etag.present?

    travel 1.day do
      assert_equal path, rails_blob_path(@blob, only_path: true)
      get path
      assert_response :success
      assert_equal @blob.download, response.body
      get path, headers: { "If-None-Match" => etag }
      assert_response :not_modified
    end
  end

  test "replacing a photo changes its URL and invalid signatures are rejected" do
    other = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new("replacement"), filename: "photo.png", content_type: "image/png", identify: false
    )
    assert_not_equal rails_blob_path(@blob, only_path: true), rails_blob_path(other, only_path: true)
    get "/rails/active_storage/blobs/proxy/invalid/photo.png"
    assert_response :not_found
  ensure
    other&.purge
  end

  test "both storefronts and cart JSON use the same permanent photo endpoint" do
    primary = Current.store
    second = Store.create!(name: "Photo test", slug: "second")
    second.store_domains.create!(hostname: "second.example.com")
    [primary, second].each do |store|
      category = store.categories.create!(name: "Photos")
      product = store.products.create!(name: "Photo item", category: category, price: 100, status: :published)
      product.image.attach(
        io: StringIO.new(@blob.download), filename: "store-photo.png", content_type: "image/png"
      )
      assert product.reload.image.attached?
      host! store == primary ? "www.example.com" : "second.example.com"
      get product_path(product)
      assert_response :success
      assert_select 'script[src^="/store-images.js?v="]', count: 1
      assert_select 'img[data-gallery-image][src*="/blobs/proxy/"]', count: 1
      assert_select 'img[data-gallery-image][fetchpriority="high"]', count: 1
      get cart_items_path, params: { ids: [product.id] }
      assert_response :success
      assert_equal rails_blob_path(product.image, only_path: true), response.parsed_body.first.fetch("image")
      product.image.purge
    end
  end
end
