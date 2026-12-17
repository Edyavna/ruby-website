require_relative "../test_helper"

class SeedAdminAccessTest < ActionDispatch::IntegrationTest
  test "seed owner can sign in only to the selected main store" do
    values = {
      "STORE_SLUG" => "main",
      "STORE_HOST" => "www.example.com",
      "ADMIN_EMAIL" => "seed-owner@example.com",
      "ADMIN_PASSWORD" => "seed-owner-password",
      "SEED_DEMO" => "0"
    }
    previous = values.keys.to_h { |key| [key, ENV[key]] }
    values.each { |key, value| ENV[key] = value }

    2.times { load Rails.root.join("db/seeds.rb") }

    assert_empty %w[localhost 127.0.0.1 ::1 www.example.com] - Current.store.store_domains.pluck(:hostname)
    owner = AdminUser.find_by!(email: values.fetch("ADMIN_EMAIL"))
    assert owner.store_memberships.owner.exists?(store: Store.find_by!(slug: "main"))
    assert_not owner.store_memberships.exists?(store: Store.find_by!(slug: "second"))

    host! "second.localhost"
    sign_in_seed_owner(owner.email, values.fetch("ADMIN_PASSWORD"))
    assert_response :unprocessable_entity
    get admin_products_path
    assert_redirected_to admin_login_path

    host! "www.example.com"
    sign_in_seed_owner(owner.email, values.fetch("ADMIN_PASSWORD"))
    assert_redirected_to admin_root_path
    get admin_products_path
    assert_response :success
  ensure
    previous&.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
  end

  private

  def sign_in_seed_owner(email, password)
    get admin_login_path
    token = Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
    post admin_login_path, params: { admin_login: { email: email, password: password } }, headers: { "X-CSRF-Token" => token }
  end
end
