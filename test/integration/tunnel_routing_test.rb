require_relative "../test_helper"

class TunnelRoutingTest < ActionDispatch::IntegrationTest
  PROXY = { "X-Forwarded-Proto" => "https", "X-Forwarded-Host" => "draw.fxtun.ru",
    "Origin" => "https://draw.fxtun.ru" }.freeze

  setup do
    @main = Current.store
    @main.store_domains.create!(hostname: "127.0.0.1")
    @second = Store.create!(slug: "second", name: "Second", telegram_username: "second_shop")
    @second.store_domains.create!(hostname: "second.localhost")
    @one = create_search_product
    @two = @second.products.create!(category: @second.categories.create!(name: "Second"),
      name: "Second product", status: :published, price: 500, sizes: ["S"])
    host! "draw.fxtun.ru"
  end

  test "local and tunnel roots keep the original paths" do
    { "localhost" => @main, "127.0.0.1" => @main, "second.localhost" => @second,
      "draw.fxtun.ru" => @main }.each do |host, store|
      host! host
      get "/", params: { store_slug: "second" }
      assert_response :success
      assert_select "body[data-store-id='#{store.id}'][data-store-base-path='']"
      assert_select 'a[href="/cart"]'
    end
    get "/s/main"
    assert_select 'a[href="/s/main/cart"]'
  end

  test "forwarded HTTPS preserves links and keeps assets at origin root" do
    host! "127.0.0.1:3000"
    get "/s/second", headers: PROXY
    assert_response :success
    assert_select 'body[data-store-base-path="/s/second"]'
    assert_select 'script[src^="/stores/second/application.js"]'
    assert_select "a[href^='/s/second/products/#{@two.id}']"
    assert_select 'a[href="/s/second/cart"]'
    get "/s/second/products/#{@two.id}", headers: PROXY
    assert_includes CGI.unescape(response.body), "https://draw.fxtun.ru/s/second/products/#{@two.id}"
    get "/s/second/admin/login", headers: PROXY
    assert_select 'form[action="/s/second/admin/login"]'
    assert_select "body[data-store-id='#{@second.id}']"
  end

  test "membership and return destination are checked within the shared session" do
    create_admin(email: "main@example.org", password: "example-password")
    create_admin(store: @second, email: "second@example.org", password: "example-password")
    get "/s/second/admin/products"
    login("", "main")
    assert_redirected_to "https://draw.fxtun.ru/admin"
    get "/admin", headers: PROXY
    assert_response :success
    get "/s/second/admin/products?q=test", headers: PROXY
    assert_redirected_to "https://draw.fxtun.ru/s/second/admin/login"
    login("/s/second", "second")
    assert_redirected_to "https://draw.fxtun.ru/s/second/admin/products?q=test"
    get "/s/second/admin/banner/edit", headers: PROXY
    assert_select 'form[action="/s/second/admin/banner"]'
    headers = PROXY.merge("X-CSRF-Token" => token)
    patch "/s/second/admin/banner", params: { banner: { title: "Tunnel" } }, headers: headers
    assert_redirected_to "https://draw.fxtun.ru/s/second/admin/banner/edit"
    assert_equal "Tunnel", @second.reload.banner.title
    assert_nil @main.reload.banner
    delete "/s/second/admin/logout", headers: headers
    assert_response :redirect
    assert_includes ["https://draw.fxtun.ru/s/second", "https://draw.fxtun.ru/s/second/"], response.location
  end

  test "products cart and favorites stay scoped with the same cookies" do
    @two.image.attach(fixture_file_upload("brand-logo.png", "image/png"))
    ids = [@one.id, @two.id]
    https!
    [["", @one], ["/s/second", @two]].each do |base, product|
      get "#{base}/products/#{(ids - [product.id]).first}"
      assert_response :not_found
      get "#{base}/cart/items", params: { ids: ids }
      assert_equal [product.id.to_s], response.parsed_body.pluck("id")
      assert_equal "#{base}/products/#{product.id}", response.parsed_body.first["url"]
      if product == @two
        image = response.parsed_body.first["image"]
        assert_match %r{\A/rails/active_storage/blobs/proxy/}, image
        refute_includes image, "store_slug"
      end
      get "#{base}/favorites", params: { ids: ids, fragment: "1" }
      assert_select ".product-card h3", text: product.name, count: 1
      get "#{base}/cart"
      headers = PROXY.merge("X-CSRF-Token" => token)
      post "#{base}/favorites/sync", params: { ids: ids, count_ids: ids }, headers: headers, as: :json
      assert_equal [product.id], response.parsed_body["selected"]
      assert cookies["favorites_visitor_#{product.store_id}"]
      post "#{base}/cart/checkout", params: { items: [{ id: (ids - [product.id]).first, quantity: 1, size: "S" }] }, headers: headers, as: :json
      assert_response :unprocessable_entity
    end
    assert_equal 2, ProductLike.where(product_id: ids).distinct.count(:visitor_key)
  end

  test "unknown or suspended stores and dedicated host prefixes fail closed" do
    get "/s/unknown"
    assert_response :not_found
    host! "localhost"
    get "/s/second"
    assert_response :not_found
    host! "second.localhost"
    get "/s/main/admin/login"
    assert_response :not_found
    host! "unknown.example.test"
    get "/"
    assert_includes [403, 404], response.status
    host! "draw.fxtun.ru"
    @second.suspended!
    get "/s/second"
    assert_response :not_found
  end

  private

  def token
    Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
  end

  def login(base, name)
    get "#{base}/admin/login", headers: PROXY
    post "#{base}/admin/login", headers: PROXY.merge("X-CSRF-Token" => token),
      params: { admin_login: { email: "#{name}@example.org", password: "example-password" } }
  end
end
