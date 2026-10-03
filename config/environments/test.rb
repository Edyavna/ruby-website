require_relative "../application"

Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = false
  config.active_storage.service = :local
  config.action_controller.perform_caching = false
  config.cache_store = :memory_store
end
