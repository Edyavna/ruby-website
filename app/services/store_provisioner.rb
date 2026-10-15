class StoreProvisioner
  def self.call(name:, slug:, hostname:, owner:, telegram_username: nil, theme_settings: {})
    Store.transaction do
      owner.save! if owner.new_record?
      store = Store.create!(name: name, slug: slug, telegram_username: telegram_username, theme_settings: theme_settings)
      store.store_domains.create!(hostname: hostname)
      store.store_memberships.create!(admin_user: owner, role: :owner)
      QualityCategory::DEFAULT_NAMES.each_with_index do |name, index|
        store.quality_categories.create!(name: name, position: index)
      end
      store.create_banner!
      store
    end
  end
end
