module StoreHosts
  TUNNEL = ENV.fetch("TUNNEL_HOST", "").strip.downcase
    .sub(%r{\Ahttps?://}, "").sub(%r{/+\z}, "").sub(/:\d+\z/, "").delete_suffix(".").presence
  DEFAULT_SLUG = ENV.fetch("DEFAULT_TUNNEL_STORE_SLUG", "main").strip.downcase

  def self.hostname(host)
    host.to_s.downcase.sub(/:\d+\z/, "").delete_suffix(".").delete_prefix("[").delete_suffix("]")
  end

  def self.allowed?(host)
    name = hostname(host)
    name == TUNNEL || StoreDomain.exists?(hostname: name)
  rescue ActiveRecord::ActiveRecordError
    false
  end
end

Rails.application.config.hosts = [StoreHosts.method(:allowed?).to_proc]
