require_relative "../test_helper"

class BannerEditorTest < ActionDispatch::IntegrationTest
  test "banner can be hidden and restored without losing content" do
    sign_in
    Banner.create!.slides.create!(slide_attributes)
    prepare_editor
    assert_select 'input[type="checkbox"][name="banner[hidden]"]'
    patch admin_banner_path, params: { banner: { hidden: "1" } }, headers: @headers
    assert_response :redirect
    banner = Current.store.banner.reload
    assert banner.hidden?
    original_title = banner.title
    get root_path
    assert_response :success
    assert_select '.hero', count: 0
    assert_select 'h1#catalog-title', text: "Коллекция"
    assert_select '.catalog-section--without-banner', count: 1
    assert_select '.category-tabs', count: 1
    patch admin_banner_path, params: { banner: { hidden: "0" } }, headers: @headers
    assert_response :redirect
    assert_not banner.reload.hidden?
    assert_equal original_title, banner.title
    get root_path
    assert_select '.hero', count: 1
    assert_select 'h2#catalog-title', count: 1
  end

  test "editing and updating banner require admin authentication" do
    get edit_admin_banner_path
    assert_redirected_to admin_login_path
    get admin_login_path
    token = Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
    patch admin_banner_path, params: { banner: { title: "Unauthorized" } }, headers: { "X-CSRF-Token" => token }
    assert_redirected_to admin_login_path
    assert_nil Banner.find_by(id: 1)
  end

  test "admin menu exposes editor and opening it does not persist settings" do
    sign_in
    get admin_menu_path
    assert_select '.store-menu-links a[href=?]', edit_admin_banner_path, text: "Баннер"
    assert_no_difference ["Banner.count", "BannerSlide.count"] do
      get edit_admin_banner_path
      assert_response :success
      assert_select 'textarea[name="banner[title]"]', text: "Вещи,\nкоторые\nне меняются"
      assert_select '[data-banner-slide-template]'
      assert_select '[data-banner-crop-field="zoom"]'
    end
  end

  test "text changes reach storefront and are escaped while uploaded images remain" do
    Banner.create!.slides.create!(slide_attributes)
    sign_in
    prepare_editor
    patch admin_banner_path, params: { banner: {
      title: "Первая строка\nВторая строка", eyebrow: "Осень", description: "Тёплые вещи",
      button_text: "Открыть коллекцию", caption: '<script>alert("x")</script>'
    } }, headers: @headers
    assert_redirected_to edit_admin_banner_path
    get root_path
    assert_select '#collection-title span', count: 2
    assert_select '#collection-title span', text: "Вторая строка"
    assert_select '.hero .eyebrow', text: "Осень"
    assert_select '.hero-collection-button', text: /Открыть коллекцию/
    assert_select '.hero script', count: 0
    assert_select '.hero-slide[alt="Кадр"]'
  end

  test "images crops alt text and ordering persist and survive text-only saves" do
    sign_in
    prepare_editor
    patch admin_banner_path, params: { banner: { slides_attributes: {
      "0" => slide_attributes(position: 1, alt: "Второе фото"),
      "1" => slide_attributes(position: 0, alt: "Первое фото")
    } } }, headers: @headers
    assert_redirected_to edit_admin_banner_path
    banner = Store.find_by!(slug: "main").banner
    assert_equal ["Первое фото", "Второе фото"], banner.slides.map(&:alt)
    slide = banner.slides.first
    blob_id = slide.image.blob_id
    get edit_admin_banner_path
    assert_response :success
    assert_select '[data-banner-crop-image][src]'
    patch admin_banner_path, params: { banner: { title: "Новый заголовок", slides_attributes: {
      "0" => { id: slide.id, image: "", crop_x: 25, crop_y: 75, zoom: 2.2, position: 0 }
    } } }, headers: @headers
    assert_redirected_to edit_admin_banner_path
    assert_equal blob_id, slide.reload.image.blob_id
    get root_path
    assert_select '.banner-custom-slide', count: 2
    assert_select '.banner-custom-slide[alt="Первое фото"][style*="--crop-x: 25.0%"]'
    assert_select '.banner-custom-slide[style*="--crop-y: 75.0%"][style*="--crop-zoom: 2.2"]'
    assert_select '.hero-slide[alt="Кадр"]', count: 0
  end

  test "invalid crop and text do not change the saved banner" do
    sign_in
    banner = Banner.create!(id: 1, title: "Сохранено")
    prepare_editor
    patch admin_banner_path, params: { banner: { title: "", slides_attributes: { "0" => slide_attributes(zoom: 4) } } }, headers: @headers
    assert_response :unprocessable_entity
    assert_equal "Сохранено", banner.reload.title
    assert_equal 0, banner.slides.count
    assert_select '.form-errors'
  end

  test "adding second image with the editor generated key saves it on storefront" do
    sign_in
    banner = Banner.create!(id: 1)
    first = banner.slides.create!(slide_attributes(alt: "Первый кадр"))
    prepare_editor
    patch admin_banner_path, params: { banner: { slides_attributes: {
      "0" => { id: first.id, position: 0, image: "" },
      "new_1792070000000_0" => slide_attributes(position: 1, alt: "Второй кадр", crop_x: 23, zoom: 1.5)
    } } }, headers: @headers
    assert_redirected_to edit_admin_banner_path
    assert_equal 2, banner.slides.reload.count
    get root_path
    assert_select '.banner-custom-slide', count: 2
    assert_select '.banner-custom-slide[alt="Второй кадр"][style*="--crop-x: 23.0%"]'
  end

  test "rejects unsupported images and too many slides" do
    sign_in
    prepare_editor
    invalid = fixture_file_upload("brand-logo.png", "image/svg+xml")
    patch admin_banner_path, params: { banner: { slides_attributes: { "0" => slide_attributes(image: invalid) } } }, headers: @headers
    assert_response :unprocessable_entity
    assert_nil Banner.find_by(id: 1)
    many = 7.times.to_h { |index| [index.to_s, slide_attributes(position: index)] }
    patch admin_banner_path, params: { banner: { slides_attributes: many } }, headers: @headers
    assert_response :unprocessable_entity
    assert_nil Banner.find_by(id: 1)
  end

  test "rejects images larger than ten megabytes" do
    sign_in
    prepare_editor
    Tempfile.create(["banner-large", ".png"]) do |file|
      file.binmode
      file.write("x" * (10.megabytes + 1))
      file.flush
      upload = Rack::Test::UploadedFile.new(file.path, "image/png")
      patch admin_banner_path, params: { banner: { slides_attributes: { "0" => slide_attributes(image: upload) } } }, headers: @headers
      assert_response :unprocessable_entity
      assert_nil Banner.find_by(id: 1)
    end
  end

  test "removing all images hides the banner without deleting banner text" do
    sign_in
    banner = Banner.create!(id: 1, title: "Остаётся")
    slide = banner.slides.create!(slide_attributes)
    prepare_editor
    patch admin_banner_path, params: { banner: { slides_attributes: { "0" => { id: slide.id, _destroy: "1" } } } }, headers: @headers
    assert_redirected_to edit_admin_banner_path
    assert_equal 0, banner.slides.count
    get root_path
    assert_equal "Остаётся", banner.reload.title
    assert_select ".hero", count: 0
    assert_select ".catalog-section--without-banner"
  end

  private

  def slide_attributes(attributes = {})
    { image: fixture_file_upload("brand-logo.png", "image/png"), position: 0,
      alt: "Кадр", crop_x: 50, crop_y: 50, zoom: 1 }.merge(attributes)
  end

  def prepare_editor
    get edit_admin_banner_path
    assert_response :success
    @headers = { "X-CSRF-Token" => Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"] }
  end

  def sign_in
    create_admin(email: "banner@example.com", password: "banner-test-password")
    get admin_login_path
    token = Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
    post admin_login_path, params: { authenticity_token: token, admin_login: { email: "banner@example.com", password: "banner-test-password" } }
    assert_response :redirect
  end
end
