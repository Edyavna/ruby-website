require_relative "../test_helper"

class StoreIsolationTest < ActionDispatch::IntegrationTest
  setup do
    @first = Current.store
    @first.update!(name: "Первый магазин", telegram_username: "seller_one")
    @owner = create_admin(email: "owner-one@example.com", password: "owner-one-password")
    @second_owner = AdminUser.new(email: "owner-two@example.com", password: "owner-two-password")
    @second = StoreProvisioner.call(name: "Второй магазин", slug: "isolation-second", hostname: "second.example.test",
      owner: @second_owner, telegram_username: "seller_two")
    @first_product = create_search_product(name: "Товар первого магазина")
    @second_category = @second.categories.create!(name: @first_product.category.name)
    @second_brand = @second.brands.create!(name: "Чужой бренд")
    @second_product = @second.products.create!(name: "Секрет второго магазина", category: @second_category,
      brand: @second_brand, price: 7000, sizes: ["S"], status: :published)
  end

  test "host selects storefront settings and unknown or suspended stores fail closed" do
    get root_path
    assert_response :success
    assert_select 'title', text: @first.name
    assert_select '.product-card h3', text: @first_product.name
    assert_select '.product-card h3', text: @second_product.name, count: 0
    host! "second.example.test"
    get root_path
    assert_response :success
    assert_select 'title', text: @second.name
    assert_select '.product-card h3', text: @second_product.name
    @second.suspended!
    get root_path
    assert_response :not_found
    host! "unknown.example.test"
    get root_path
    assert_includes [403, 404], response.status
  end

  test "foreign product ids are unavailable in details favorites archive and checkout" do
    get product_path(@second_product)
    assert_response :not_found
    get favorites_path, params: { fragment: "1", ids: [@first_product.id, @second_product.id] }
    assert_select '.product-card', count: 1
    assert_select '.product-card h3', text: @first_product.name
    get cart_items_path, params: { ids: [@first_product.id, @second_product.id] }
    assert_equal [@first_product.id.to_s], response.parsed_body.map { |row| row["id"] }
    get cart_path
    token = csrf_token
    post cart_checkout_path, params: { items: [{ id: @second_product.id, size: "S", quantity: 1 }] }, headers: { "X-CSRF-Token" => token }, as: :json
    assert_response :unprocessable_entity
    @second_product.archived!
    get archived_product_path(@second_product)
    assert_response :not_found
    get archive_path
    assert_select '.product-card', count: 0
  end

  test "admin membership is required even with valid credentials and a reused session" do
    host! "second.example.test"
    sign_in(@owner.email, "owner-one-password")
    assert_response :unprocessable_entity
    host! "www.example.com"
    sign_in(@owner.email, "owner-one-password")
    assert_response :redirect
    host! "second.example.test"
    get admin_products_path
    assert_redirected_to admin_login_path
  end

  test "admin cannot read edit delete or attach relationships belonging to another store" do
    sign_in(@owner.email, "owner-one-password")
    get admin_products_path
    assert_response :success
    token = csrf_token
    assert_select '.admin-product-cell strong', text: @second_product.name, count: 0
    get edit_admin_product_path(@second_product)
    assert_response :not_found
    patch admin_product_path(@second_product), params: { product: { name: "Hacked" } }, headers: { "X-CSRF-Token" => token }
    assert_response :not_found
    delete admin_brand_path(@second_brand), headers: { "X-CSRF-Token" => token }
    assert_response :not_found
    patch admin_product_path(@first_product), params: { product: { category_id: @second_category.id, store_id: @second.id } }, headers: { "X-CSRF-Token" => token }
    assert_response :not_found
    patch admin_product_path(@first_product), params: { product: { brand_id: @second_brand.id } }, headers: { "X-CSRF-Token" => token }
    assert_response :not_found
    assert_equal @first.id, @first_product.reload.store_id
    assert_not_equal @second_category.id, @first_product.category_id
    assert_equal "Секрет второго магазина", @second_product.reload.name
  end

  test "brands and banners can have the same names but are independent" do
    @second.banner.slides.create!(image: fixture_file_upload("brand-logo.png", "image/png"), position: 0)
    first_brand = @first.brands.create!(name: @second_brand.name)
    first_banner = @first.create_banner!(title: "Первый баннер")
    sign_in(@owner.email, "owner-one-password")
    get edit_admin_banner_path
    token = csrf_token
    patch admin_banner_path, params: { banner: { title: "Обновлённый первый баннер", store_id: @second.id } }, headers: { "X-CSRF-Token" => token }
    assert_response :redirect
    assert_equal "Обновлённый первый баннер", first_banner.reload.title
    assert_not_equal first_banner.title, @second.banner.reload.title
    patch admin_banner_path, params: { banner: { hidden: "1" } }, headers: { "X-CSRF-Token" => token }
    assert_response :redirect
    assert first_banner.reload.hidden?
    assert_not @second.banner.reload.hidden?
    host! "second.example.test"
    get root_path
    assert_select '.hero', count: 1
    host! "www.example.com"
    patch admin_brand_path(first_brand), params: { brand: { description: "Только первый" } }, headers: { "X-CSRF-Token" => token }
    assert_response :redirect
    assert_nil @second_brand.reload.description
  end

  test "statistics and favorite synchronization do not affect the other store" do
    ProductView.create!(product: @first_product, visitor_key: "first")
    ProductView.create!(product: @second_product, visitor_key: "second")
    ProductLike.create!(product: @second_product, visitor_key: "same-key")
    get root_path
    post sync_favorites_path, params: { ids: [@second_product.id], count_ids: [@second_product.id] }, headers: { "X-CSRF-Token" => csrf_token }, as: :json
    assert_response :no_content
    assert_equal 1, @second_product.product_likes.count
    sign_in(@owner.email, "owner-one-password")
    get admin_statistics_path
    assert_response :success
    assert_includes response.body, @first_product.name
    assert_not_includes response.body, @second_product.name
    assert_not_includes response.body, @second_brand.name
  end

  test "storefront customization is developer controlled and isolated" do
    @first.update!(theme_settings: { accent: "#123456" }, about_text: "О первом магазине")
    sign_in(@owner.email, "owner-one-password")
    get "/admin/store_settings/edit"
    assert_response :not_found
    patch "/admin/store_settings", params: { store: { name: "Изменено" } }
    assert_response :not_found
    assert_equal "Первый магазин", @first.reload.name
    get root_path
    assert_select 'html[style*="--accent: #123456"]'
    assert_select 'link[href*="/stores/main/application.css"]', count: 1
    assert_select 'script[src*="/stores/main/application.js"]', count: 1
    get about_path
    assert_includes response.body, "О первом магазине"
    get admin_products_path
    assert_select 'link[href*="/stores/main/"]', count: 0
    assert_select 'script[src*="/stores/main/"]', count: 0
    host! "second.example.test"
    get root_path
    assert_select 'link[href*="/stores/main/"]', count: 0
    assert_select 'script[src*="/stores/main/"]', count: 0
  end

  test "store templates override shared pages only for that storefront" do
    directory = Rails.root.join("app/views/stores/isolation-second/store_pages")
    FileUtils.mkdir_p(directory)
    template = directory.join("about.html.erb")
    File.write(template, '<h1 id="custom-store-page">Custom storefront</h1>')
    begin
      host! "second.example.test"
      get about_path
      assert_response :success
      assert_select "#custom-store-page", text: "Custom storefront"
      host! "www.example.com"
      get about_path
      assert_select "#custom-store-page", count: 0
      assert_select "#about-title", count: 1
    ensure
      File.delete(template) if File.exist?(template)
      remove_empty_frontend_directories
      ActionView::LookupContext::DetailsKey.clear
    end
  end

  test "complete storefront uses its own templates and scripts without loading shared copies" do
    paths = [Rails.root.join("public/stores", @second.slug), Rails.root.join("app/views/stores", @second.slug)]
    original_files = paths.flat_map { |path| Dir.glob(path.join("**/*"), File::FNM_DOTMATCH).select { |entry| File.file?(entry) } }
    begin
      StoreFrontend.create!(@second.slug)
      assert_raises(ArgumentError) { StoreFrontend.create!(@second.slug) }
      host! "second.example.test"
      get cart_path
      assert_response :success
      assert_select 'link[href*="/stores/isolation-second/application.css"]', count: 1
      assert_select 'script[src*="/stores/isolation-second/cart.js"]', count: 1
      assert_select 'script[src^="/cart.js"]', count: 0
      assert_select 'script[src^="/application.js"]', count: 0
      assert_select 'script[src*="/stores/isolation-second/application.js"]', count: 1
      assert_select 'script[src*="/stores/main/"]', count: 0
      File.write(paths.last.join("store_pages/about.html.erb"), '<h1 id="independent-about">Independent page</h1>')
      get about_path
      assert_select "#independent-about", count: 1
      host! "www.example.com"
      get about_path
      assert_select "#independent-about", count: 0
    ensure
      paths.flat_map { |path| Dir.glob(path.join("**/*"), File::FNM_DOTMATCH) }.each do |path|
        File.delete(path) if File.file?(path) && !original_files.include?(path)
      end
      remove_empty_frontend_directories
      ActionView::LookupContext::DetailsKey.clear
    end
  end

  test "database rejects cross-store references even when model validations are bypassed" do
    assert_raises ActiveRecord::InvalidForeignKey do
      Product.transaction(requires_new: true) { @first_product.update_columns(brand_id: @second_brand.id) }
    end
    assert_nil @first_product.reload.brand_id
  end

  test "a foreign blob cannot be reused through banner upload parameters" do
    @second_brand.logo.attach(fixture_file_upload("brand-logo.png", "image/png"))
    sign_in(@owner.email, "owner-one-password")
    get edit_admin_banner_path
    patch admin_banner_path, params: { banner: { slides_attributes: { "0" => {
      image: @second_brand.logo.blob.signed_id, position: 0
    } } } }, headers: { "X-CSRF-Token" => csrf_token }
    assert_response :unprocessable_entity
    assert_nil @first.reload.banner
    assert @second_brand.reload.logo.attached?
  end

  test "provisioning is atomic and creates no demo products" do
    assert_equal [@second_product.id], @second.products.pluck(:id)
    assert_equal QualityCategory::DEFAULT_NAMES.size, @second.quality_categories.count
    assert @second.store_memberships.owner.exists?(admin_user: @second_owner)
    assert_no_difference ["Store.count", "AdminUser.count", "Banner.count"] do
      assert_raises ActiveRecord::RecordInvalid do
        StoreProvisioner.call(name: "Invalid", slug: "new-invalid", hostname: "second.example.test",
          owner: AdminUser.new(email: "new-owner@example.com", password: "new-owner-password"))
      end
    end
  end

  test "revoking membership invalidates existing admin access" do
    sign_in(@owner.email, "owner-one-password")
    @first.store_memberships.find_by!(admin_user: @owner).destroy!
    get admin_products_path
    assert_redirected_to admin_login_path
  end

  test "banner slide ids from another store cannot be modified" do
    slide = @second.banner.slides.create!(image: fixture_file_upload("brand-logo.png", "image/png"), position: 0)
    @first.create_banner!
    sign_in(@owner.email, "owner-one-password")
    get edit_admin_banner_path
    patch admin_banner_path, params: { banner: { slides_attributes: { "0" => { id: slide.id, _destroy: "1" } } } }, headers: { "X-CSRF-Token" => csrf_token }
    assert_response :not_found
    assert BannerSlide.exists?(slide.id)
  end

  test "admin theme is scoped to that store and never loaded on its storefront" do
    directory = Rails.root.join("public/stores", @second.slug)
    FileUtils.mkdir_p(directory)
    stylesheet = directory.join("admin.css")
    File.write(stylesheet, ":root { color-scheme: dark; }")
    begin
      host! "second.example.test"
      get admin_login_path
      assert_response :success
      assert_select 'link[href*="/stores/isolation-second/admin.css"]', count: 1
      assert_select 'meta[name="color-scheme"][content="dark"]', count: 1
      sign_in(@second_owner.email, "owner-two-password")
      get admin_products_path
      assert_response :success
      assert_select 'link[href*="/stores/isolation-second/admin.css"]', count: 1
      get root_path
      assert_select 'link[href*="admin.css"]', count: 0
      host! "www.example.com"
      get admin_login_path
      assert_select 'link[href*="admin.css"]', count: 0
      assert_select 'meta[name="color-scheme"][content="light"]', count: 1
    ensure
      File.delete(stylesheet) if stylesheet.file?
      remove_empty_frontend_directories
    end
  end

  private

  def remove_empty_frontend_directories
    %w[public/stores app/views/stores].each do |base|
      root = Rails.root.join(base, @second.slug)
      next unless root.directory?

      directories = Dir.glob(root.join("**/*")).select { |path| File.directory?(path) }
      directories.sort_by(&:length).reverse_each do |path|
        Dir.rmdir(path) if Dir.empty?(path)
      end
      Dir.rmdir(root) if Dir.empty?(root)
    end
  end

  def csrf_token
    Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
  end

  def sign_in(email, password)
    get admin_login_path
    post admin_login_path, params: { admin_login: { email: email, password: password } }, headers: { "X-CSRF-Token" => csrf_token }
  end
end
