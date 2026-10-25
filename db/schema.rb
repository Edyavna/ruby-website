# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_10_25_190000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "idx_on_blob_id_variation_digest_f36bede0d9", unique: true
  end

  create_table "admin_users", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.string "password_digest", null: false
    t.bigint "session_version", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index "lower((email)::text)", name: "index_admin_users_on_lower_email", unique: true
  end

  create_table "banner_slides", force: :cascade do |t|
    t.string "alt", default: "", null: false
    t.bigint "banner_id", null: false
    t.datetime "created_at", null: false
    t.float "crop_x", default: 50.0, null: false
    t.float "crop_y", default: 50.0, null: false
    t.integer "position", default: 0, null: false
    t.datetime "updated_at", null: false
    t.float "zoom", default: 1.0, null: false
    t.index ["banner_id"], name: "index_banner_slides_on_banner_id"
  end

  create_table "banners", force: :cascade do |t|
    t.string "button_text", default: "Смотреть коллекцию", null: false
    t.string "caption", default: "Новая классика", null: false
    t.datetime "created_at", null: false
    t.text "description", default: "Спокойные силуэты. Продуманные детали.\nНовая классика на каждый день.", null: false
    t.string "eyebrow", default: "Новая коллекция", null: false
    t.boolean "hidden", default: false, null: false
    t.bigint "store_id", null: false
    t.text "title", default: "Вещи,\nкоторые\nне меняются", null: false
    t.datetime "updated_at", null: false
    t.index ["store_id"], name: "index_banners_on_store_id"
    t.index ["store_id"], name: "one_banner_per_store", unique: true
  end

  create_table "brands", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "description"
    t.string "name", limit: 80, null: false
    t.bigint "store_id", null: false
    t.datetime "updated_at", null: false
    t.index "store_id, lower((name)::text)", name: "index_brands_on_store_and_lower_name", unique: true
    t.index ["id", "store_id"], name: "index_brands_on_id_and_store_id", unique: true
    t.index ["store_id"], name: "index_brands_on_store_id"
  end

  create_table "categories", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "store_id", null: false
    t.datetime "updated_at", null: false
    t.index ["id", "store_id"], name: "index_categories_on_id_and_store_id", unique: true
    t.index ["store_id", "name"], name: "index_categories_on_store_id_and_name", unique: true
    t.index ["store_id"], name: "index_categories_on_store_id"
  end

  create_table "product_likes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "product_id", null: false
    t.string "visitor_key", null: false
    t.index ["created_at"], name: "index_product_likes_on_created_at"
    t.index ["product_id"], name: "index_product_likes_on_product_id"
    t.index ["visitor_key", "product_id"], name: "index_product_likes_on_visitor_key_and_product_id", unique: true
  end

  create_table "product_variants", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "product_id", null: false
    t.integer "quantity", default: 0, null: false
    t.string "size", default: "", null: false
    t.datetime "updated_at", null: false
    t.index ["product_id", "size"], name: "index_product_variants_on_product_id_and_size", unique: true
    t.index ["product_id"], name: "index_product_variants_on_product_id"
    t.check_constraint "quantity >= 0 AND quantity <= 99999", name: "variant_quantity_range"
  end

  create_table "product_views", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "product_id", null: false
    t.string "visitor_key", null: false
    t.index ["created_at"], name: "index_product_views_on_created_at"
    t.index ["product_id", "created_at"], name: "index_product_views_on_product_id_and_created_at"
    t.index ["product_id"], name: "index_product_views_on_product_id"
  end

  create_table "products", force: :cascade do |t|
    t.bigint "brand_id"
    t.string "brand_name", limit: 80
    t.bigint "category_id"
    t.string "color"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "name", null: false
    t.decimal "price", precision: 10, scale: 2, null: false
    t.bigint "quality_category_id"
    t.integer "quantity", default: 1, null: false
    t.string "sizes", default: [], null: false, array: true
    t.integer "status", default: 0, null: false
    t.bigint "store_id", null: false
    t.datetime "updated_at", null: false
    t.index ["brand_id"], name: "index_products_on_brand_id"
    t.index ["category_id"], name: "index_products_on_category_id"
    t.index ["price"], name: "index_products_on_price"
    t.index ["quality_category_id"], name: "index_products_on_quality_category_id"
    t.index ["status"], name: "index_products_on_status"
    t.index ["store_id", "category_id"], name: "index_products_on_store_id_and_category_id"
    t.index ["store_id", "status", "created_at"], name: "index_products_on_store_id_and_status_and_created_at"
    t.index ["store_id"], name: "index_products_on_store_id"
    t.check_constraint "quantity >= 0 AND quantity <= 99999", name: "products_quantity_range"
  end

  create_table "quality_categories", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name", limit: 80, null: false
    t.integer "position", default: 100, null: false
    t.bigint "store_id", null: false
    t.datetime "updated_at", null: false
    t.index "store_id, lower((name)::text)", name: "index_quality_categories_on_store_and_lower_name", unique: true
    t.index ["id", "store_id"], name: "index_quality_categories_on_id_and_store_id", unique: true
    t.index ["store_id"], name: "index_quality_categories_on_store_id"
  end

  create_table "store_domains", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "hostname", null: false
    t.bigint "store_id", null: false
    t.datetime "updated_at", null: false
    t.index ["hostname"], name: "index_store_domains_on_hostname", unique: true
    t.index ["store_id"], name: "index_store_domains_on_store_id"
  end

  create_table "store_memberships", force: :cascade do |t|
    t.bigint "admin_user_id", null: false
    t.datetime "created_at", null: false
    t.integer "role", default: 1, null: false
    t.bigint "store_id", null: false
    t.datetime "updated_at", null: false
    t.index ["admin_user_id"], name: "index_store_memberships_on_admin_user_id"
    t.index ["store_id", "admin_user_id"], name: "index_store_memberships_on_store_id_and_admin_user_id", unique: true
    t.index ["store_id"], name: "index_store_memberships_on_store_id"
    t.check_constraint "role = ANY (ARRAY[0, 1])", name: "store_memberships_role_range"
  end

  create_table "stores", force: :cascade do |t|
    t.text "about_text", default: "", null: false
    t.datetime "created_at", null: false
    t.boolean "legacy_browser_state", default: false, null: false
    t.string "name", null: false
    t.string "slug", null: false
    t.integer "status", default: 0, null: false
    t.string "telegram_username"
    t.jsonb "theme_settings", default: {}, null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_stores_on_slug", unique: true
    t.check_constraint "status = ANY (ARRAY[0, 1])", name: "stores_status_range"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "banner_slides", "banners"
  add_foreign_key "banners", "stores"
  add_foreign_key "brands", "stores"
  add_foreign_key "categories", "stores"
  add_foreign_key "product_likes", "products"
  add_foreign_key "product_variants", "products"
  add_foreign_key "product_views", "products"
  add_foreign_key "products", "brands"
  add_foreign_key "products", "brands", column: ["brand_id", "store_id"], primary_key: ["id", "store_id"], name: "products_brands_same_store"
  add_foreign_key "products", "categories"
  add_foreign_key "products", "categories", column: ["category_id", "store_id"], primary_key: ["id", "store_id"], name: "products_categories_same_store"
  add_foreign_key "products", "quality_categories"
  add_foreign_key "products", "quality_categories", column: ["quality_category_id", "store_id"], primary_key: ["id", "store_id"], name: "products_quality_categories_same_store"
  add_foreign_key "products", "stores"
  add_foreign_key "quality_categories", "stores"
  add_foreign_key "store_domains", "stores"
  add_foreign_key "store_memberships", "admin_users"
  add_foreign_key "store_memberships", "stores"
end
