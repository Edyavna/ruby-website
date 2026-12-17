# Runtime secrets stay in ENV; store identity lives in the database.
store = Store.find_or_create_by!(slug: ENV.fetch("STORE_SLUG", "main")) do |record|
  record.name = ENV.fetch("STORE_NAME", "LINE objects")
  record.telegram_username = ENV["STORE_TELEGRAM_USERNAME"]
end
[ENV.fetch("STORE_HOST", "localhost"), "localhost", "127.0.0.1", "::1"].uniq.each do |host|
  store.store_domains.find_or_create_by!(hostname: host)
end

second_store = Store.find_or_create_by!(slug: "second") do |record|
  record.name = "Второй магазин"
end
second_store.store_domains.find_or_create_by!(hostname: "second.localhost")
seed_stores = [store, second_store].uniq(&:id)

if ENV['ADMIN_EMAIL'].present? && ENV['ADMIN_PASSWORD'].present?
  admin = AdminUser.find_or_initialize_by(email: ENV['ADMIN_EMAIL'].strip.downcase)
  abort "Existing administrator password does not match" if admin.persisted? && !admin.authenticate(ENV['ADMIN_PASSWORD'])
  admin.password = ENV['ADMIN_PASSWORD'] if admin.new_record?
  admin.save!
  store.store_memberships.find_or_create_by!(admin_user: admin) { |membership| membership.role = :owner }
end

seed_stores.each do |seed_store|
  QualityCategory::DEFAULT_NAMES.each_with_index do |name, position|
    seed_store.quality_categories.find_or_create_by!(name: name) { |quality| quality.position = position }
  end
  seed_store.create_banner! unless seed_store.banner
end

if ENV["SEED_DEMO"] == "1" && !Rails.env.production?
  tops = store.categories.find_or_create_by!(name: "Футболки")
  shirts = store.categories.find_or_create_by!(name: "Рубашки")
  pants = store.categories.find_or_create_by!(name: "Брюки")

  [
    ["Футболка Essential", tops, "Молочный", 2900, %w[S M L]],
    ["Рубашка Relaxed", shirts, "Шалфей", 6400, %w[S M]],
    ["Брюки Straight", pants, "Графит", 7900, %w[M L]],
    ["Футболка Heavy", tops, "Какао", 3600, %w[S L]]
  ].each do |name, category, color, price, sizes|
    store.products.find_or_create_by!(name:) do |product|
      product.assign_attributes(category:, color:, price:, sizes:, status: :published)
    end
  end
end
