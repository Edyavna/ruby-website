if ENV['ADMIN_EMAIL'].present? && ENV['ADMIN_PASSWORD'].present?
  admin = AdminUser.find_or_initialize_by(email: ENV['ADMIN_EMAIL'])
  admin.password = ENV['ADMIN_PASSWORD'] if admin.new_record?
  admin.save!
end

QualityCategory::DEFAULT_NAMES.each_with_index do |name, position|
  QualityCategory.find_or_create_by!(name: name) { |quality| quality.position = position }
end

tops = Category.find_or_create_by!(name: "Футболки")
shirts = Category.find_or_create_by!(name: "Рубашки")
pants = Category.find_or_create_by!(name: "Брюки")

[
  ["Футболка Essential", tops, "Молочный", 2900, %w[S M L]],
  ["Рубашка Relaxed", shirts, "Шалфей", 6400, %w[S M]],
  ["Брюки Straight", pants, "Графит", 7900, %w[M L]],
  ["Футболка Heavy", tops, "Какао", 3600, %w[S L]]
].each do |name, category, color, price, sizes|
  Product.find_or_create_by!(name:) do |product|
    product.assign_attributes(category:, color:, price:, sizes:, status: :published)
  end
end
