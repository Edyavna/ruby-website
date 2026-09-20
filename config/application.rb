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
  end
end
