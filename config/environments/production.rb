require_relative "../application"

Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = true
  config.require_master_key = true
  config.force_ssl = true
  config.active_storage.service = :local
end
