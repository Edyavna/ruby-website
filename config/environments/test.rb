# Exercise normalization and keep routing tests independent of the local tunnel.
ENV["TUNNEL_HOST"] = " https://DRAW.fxtun.ru.:443/ "
ENV["DEFAULT_TUNNEL_STORE_SLUG"] = "main"
require_relative "../application"

Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = false
  config.active_storage.service = :local
  config.action_controller.perform_caching = false
  config.cache_store = :memory_store
end
