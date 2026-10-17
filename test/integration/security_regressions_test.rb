require_relative "../test_helper"

class SecurityRegressionsTest < ActionDispatch::IntegrationTest
  setup do
    @admin = create_admin(email: "security-test@example.com", password: "security-test-password")
  end

  test "direct uploads and disk writes are blocked without allocating blobs" do
    [false, true].each do |authenticated|
      sign_in if authenticated
      assert_no_difference "ActiveStorage::Blob.count" do
        post "/rails/active_storage/direct_uploads", params: {
          blob: { filename: "test.txt", byte_size: 4, checksum: "test", content_type: "text/plain" }
        }
        assert_response :not_found
        put "/rails/active_storage/disk/invalid-token", params: "test"
        assert_response :not_found
      end
    end
  end

  test "signed image downloads still work" do
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new("test-image"), filename: "test.png", content_type: "image/png", identify: false
    )
    get rails_blob_path(blob, only_path: true)
    assert_response :redirect
    follow_redirect!
    assert_response :success
    assert_equal "test-image", response.body
  ensure
    blob&.purge
  end

  test "logout rejects a copied cookie and other active sessions" do
    sign_in
    copied = copied_client
    other = open_session
    sign_in(other)
    delete admin_logout_path, headers: { "X-CSRF-Token" => csrf_token }
    assert_equal 1, @admin.reload.session_version
    [copied, other].each do |client|
      client.get admin_root_path
      client.assert_redirected_to admin_login_path
    end
  end

  test "password changes reject an existing cookie" do
    sign_in
    copied = copied_client
    @admin.update!(password: "replacement-test-password")
    copied.get admin_root_path
    copied.assert_redirected_to admin_login_path
  end

  test "session expires twelve hours after login" do
    sign_in
    travel 12.hours + 1.second do
      get admin_root_path
      assert_redirected_to admin_login_path
    end
  end

  test "request parameter filtering hides nested passwords and tokens" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    filtered = filter.filter({
      "admin_login" => { "email" => "test@example.com", "password" => "nonsecret-test-marker" },
      "password_confirmation" => "nonsecret-test-marker", "access_token" => "test-token",
      "secret_key_base" => "test-secret"
    })
    assert_equal "[FILTERED]", filtered.dig("admin_login", "password")
    assert_equal "[FILTERED]", filtered["password_confirmation"]
    assert_equal "[FILTERED]", filtered["access_token"]
    assert_equal "[FILTERED]", filtered["secret_key_base"]
    assert_equal "test@example.com", filtered.dig("admin_login", "email")
  end

  test "failed login logs a filtered password instead of the submitted value" do
    output = StringIO.new
    previous_logger = ActionController::Base.logger
    ActionController::Base.logger = ActiveSupport::Logger.new(output)
    get admin_login_path
    post admin_login_path,
      params: { admin_login: { email: @admin.email, password: "nonsecret-log-test-marker" } },
      headers: { "X-CSRF-Token" => csrf_token }
    assert_response :unprocessable_entity
    assert_includes output.string, "[FILTERED]"
    assert_not_includes output.string, "nonsecret-log-test-marker"
  ensure
    ActionController::Base.logger = previous_logger
  end

  private

  def csrf_token(client = self)
    Nokogiri::HTML(client.response.body).at_css('meta[name="csrf-token"]')["content"]
  end

  def sign_in(client = self)
    client.get admin_login_path
    client.post admin_login_path,
      params: { admin_login: { email: @admin.email, password: "security-test-password" } },
      headers: { "X-CSRF-Token" => csrf_token(client) }
    client.assert_redirected_to admin_root_path
    client.get admin_root_path
    client.assert_response :success
  end

  def copied_client
    cookie_name = Rails.application.config.session_options[:key]
    open_session.tap { |client| client.cookies[cookie_name] = cookies[cookie_name] }
  end
end
