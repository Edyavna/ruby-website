# Register custom store hosts without accepting arbitrary Host headers.
Rails.application.config.hosts << lambda do |host|
  hostname = host.to_s.downcase.sub(/:\d+\z/, "").delete_suffix(".")
  StoreDomain.exists?(hostname: hostname)
rescue ActiveRecord::ActiveRecordError
  false
end
