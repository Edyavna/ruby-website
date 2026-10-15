namespace :stores do
  desc "Create a store, domain, owner and initial settings without demo products"
  task create: :environment do
    email = ENV.fetch("STORE_OWNER_EMAIL").strip.downcase
    password = ENV.fetch("STORE_OWNER_PASSWORD")
    owner = AdminUser.find_by(email: email)
    if owner
      abort "Existing owner's password does not match" unless owner.authenticate(password)
    else
      owner = AdminUser.new(email: email, password: password)
    end
    store = StoreProvisioner.call(name: ENV.fetch("STORE_NAME"), slug: ENV.fetch("STORE_SLUG"),
      hostname: ENV.fetch("STORE_HOST"), owner: owner, telegram_username: ENV["STORE_TELEGRAM_USERNAME"])
    StoreFrontend.create!(store.slug)
    puts "Created store #{store.slug} (ID #{store.id})"
  end

  desc "Create independent frontend files for an existing store without overwriting custom files"
  task frontend: :environment do
    store = Store.find_by!(slug: ENV.fetch("STORE_SLUG"))
    StoreFrontend.create!(store.slug)
    puts "Created frontend files for #{store.slug}"
  end
end
