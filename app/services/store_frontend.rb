require "fileutils"

class StoreFrontend
  ASSETS = %w[application.css application.js cart.js home-navigation.js product-details.js product-share.js store-state.js].freeze
  VIEW_DIRECTORIES = %w[cart catalog products store_pages shared layouts].freeze

  def self.installed?(slug)
    Rails.root.join("public/stores", slug, ".complete").file?
  end

  def self.create!(slug)
    raise ArgumentError, "Invalid store slug" unless slug.match?(/\A[a-z0-9]+(?:-[a-z0-9]+)*\z/)
    raise ArgumentError, "Frontend already exists for #{slug}" if installed?(slug)

    assets = Rails.root.join("public/stores", slug)
    views = Rails.root.join("app/views/stores", slug)
    # Preserve any earlier custom files; fill in only missing starter files.
    FileUtils.mkdir_p([assets, views])
    ASSETS.each do |filename|
      destination = assets.join(filename)
      FileUtils.cp(Rails.root.join("public", filename), destination) unless destination.exist?
    end
    VIEW_DIRECTORIES.each do |directory|
      source = Rails.root.join("app/views", directory)
      Dir.glob(source.join("**/*")).each do |path|
        next unless File.file?(path)

        destination = views.join(Pathname.new(path).relative_path_from(Rails.root.join("app/views")))
        FileUtils.mkdir_p(destination.dirname)
        FileUtils.cp(path, destination) unless destination.exist?
      end
    end
    File.write(assets.join(".complete"), "Independent storefront files\n")
  end
end
