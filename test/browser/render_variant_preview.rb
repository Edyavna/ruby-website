ActiveRecord::Base.transaction do
  %w[main second].each do |slug|
    store = Store.find_by(slug: slug) || Store.create!(name: slug, slug: slug)
    hostname = slug == "main" ? "www.example.com" : "second.example.com"
    store.store_domains.find_or_create_by!(hostname: hostname)
    Current.store = store
    category = store.categories.create!(name: "Variants preview")
    product = store.products.create!(category: category, name: "Футболка для проверки размеров", price: 3500, status: :published, variant_quantities: {"S" => "1", "M" => "3", "L" => "0"})
    session = ActionDispatch::Integration::Session.new(Rails.application)
    session.host! hostname
    session.get("/products/#{product.id}", headers: {"Sec-Purpose" => "prefetch"})
    raise session.response.status.to_s unless session.response.status == 200
    File.write("/preview/#{slug}-product.html", session.response.body)
    session.get("/cart")
    File.write("/preview/#{slug}-cart.html", session.response.body)
    session.get("/cart/items", params: {ids: [product.id]})
    File.write("/preview/#{slug}-items.json", session.response.body)
  end
  raise ActiveRecord::Rollback
end
puts "Rendered variants preview; transaction rolled back"
