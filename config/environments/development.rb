require_relative "../application"

Rails.application.configure do
  config.enable_reloading = true
  config.eager_load = false
  config.consider_all_requests_local = true
  config.action_controller.perform_caching = false
  # FileStore can fail on Windows when rate_limit updates its counter atomically.
  config.cache_store = :memory_store
  config.active_storage.service = :local
end
