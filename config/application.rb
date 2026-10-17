require_relative "boot"

require "rails"
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "action_controller/railtie"
require "action_view/railtie"
require "active_storage/engine"

Bundler.require(*Rails.groups)

module TgStore
  class Application < Rails::Application
    config.load_defaults 8.0
    config.time_zone = "Europe/Moscow"
    config.i18n.default_locale = :ru
    config.i18n.available_locales = %i[ru en]
    # Меняем ключ при разработке, чтобы старые поврежденные cookies не ломали формы.
    config.session_store :cookie_store,
      key: "_tg_store_session_v2",
      secure: Rails.env.production? && ENV.fetch("RAILS_FORCE_SSL", "true") != "false",
      httponly: true,
      same_site: :lax
  end
end

