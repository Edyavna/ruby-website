class IntroduceStores < ActiveRecord::Migration[8.1]
  OWNED_TABLES = %i[products categories brands quality_categories banners].freeze

  def up
    create_table :stores do |t|
      t.string :name, null: false
      t.string :slug, null: false
      t.integer :status, default: 0, null: false
      t.string :telegram_username
      t.text :about_text, default: "", null: false
      t.jsonb :theme_settings, default: {}, null: false
      t.boolean :legacy_browser_state, default: false, null: false
      t.timestamps
    end
    add_index :stores, :slug, unique: true
    add_check_constraint :stores, "status IN (0, 1)", name: "stores_status_range"
    create_table :store_domains do |t|
      t.references :store, null: false, foreign_key: true
      t.string :hostname, null: false
      t.timestamps
    end
    add_index :store_domains, :hostname, unique: true
    create_table :store_memberships do |t|
      t.references :store, null: false, foreign_key: true
      t.references :admin_user, null: false, foreign_key: true
      t.integer :role, default: 1, null: false
      t.timestamps
    end
    add_index :store_memberships, [:store_id, :admin_user_id], unique: true
    add_check_constraint :store_memberships, "role IN (0, 1)", name: "store_memberships_role_range"

    name = connection.quote(ENV.fetch("STORE_NAME", "LINE objects"))
    contact = connection.quote(ENV["STORE_TELEGRAM_USERNAME"].to_s.strip.delete_prefix("@"))
    store_id = select_value("INSERT INTO stores (name, slug, telegram_username, legacy_browser_state, created_at, updated_at) VALUES (#{name}, 'main', #{contact}, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP) RETURNING id").to_i
    hosts = [ENV["STORE_HOST"].presence, "localhost", "127.0.0.1", "::1"].compact
    hosts += ["www.example.com", "example.com"] if Rails.env.test?
    hosts.map(&:downcase).uniq.each do |host|
      execute "INSERT INTO store_domains (store_id, hostname, created_at, updated_at) VALUES (#{store_id}, #{connection.quote(host)}, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)"
    end
    execute "INSERT INTO store_memberships (store_id, admin_user_id, role, created_at, updated_at) SELECT #{store_id}, id, 0, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP FROM admin_users"

    OWNED_TABLES.each do |table|
      add_reference table, :store, foreign_key: true
      execute "UPDATE #{table} SET store_id = #{store_id}"
      change_column_null table, :store_id, false
    end
    remove_index :categories, :name
    add_index :categories, [:store_id, :name], unique: true
    %i[brands quality_categories].each do |table|
      remove_index table, name: "index_#{table}_on_lower_name"
      add_index table, "store_id, lower(name)", unique: true, name: "index_#{table}_on_store_and_lower_name"
    end
    add_index :banners, :store_id, unique: true, name: "one_banner_per_store"
    add_index :products, [:store_id, :status, :created_at]
    add_index :products, [:store_id, :category_id]
    %i[categories brands quality_categories].each do |table|
      add_index table, [:id, :store_id], unique: true
      column = { categories: :category_id, brands: :brand_id, quality_categories: :quality_category_id }.fetch(table)
      add_foreign_key :products, table, column: [column, :store_id], primary_key: [:id, :store_id], name: "products_#{table}_same_store"
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Restore a database backup: removing store ownership would mix customer data."
  end
end
