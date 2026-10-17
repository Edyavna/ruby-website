require_relative "../application"

Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = true
  # Credentials remain available, but this deployment uses SECRET_KEY_BASE in ENV.
  config.require_master_key = ENV["SECRET_KEY_BASE"].blank?
  config.force_ssl = ENV.fetch("RAILS_FORCE_SSL", "true") != "false"
  config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }
  config.public_file_server.enabled = true
  config.logger = ActiveSupport::Logger.new($stdout)
  config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
  config.active_storage.service = :local
end
