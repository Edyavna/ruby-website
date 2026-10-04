class CreateBrands < ActiveRecord::Migration[8.0]
  def up
    create_table :brands do |t|
      t.string :name, null: false, limit: 80
      t.timestamps
    end
    add_index :brands, "lower(name)", unique: true, name: "index_brands_on_lower_name"
    add_reference :products, :brand, foreign_key: true
    execute <<~SQL
      INSERT INTO brands (name, created_at, updated_at)
      SELECT min(trim(brand_name)), CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
      FROM products WHERE trim(coalesce(brand_name, '')) <> ''
      GROUP BY lower(trim(brand_name));
      UPDATE products SET brand_id = brands.id
      FROM brands WHERE lower(trim(products.brand_name)) = lower(brands.name);
      INSERT INTO active_storage_attachments (name, record_type, record_id, blob_id, created_at)
      SELECT DISTINCT ON (p.brand_id) 'logo', 'Brand', p.brand_id, a.blob_id, CURRENT_TIMESTAMP
      FROM products p JOIN active_storage_attachments a
        ON a.record_type = 'Product' AND a.record_id = p.id AND a.name = 'brand_logo'
      WHERE p.brand_id IS NOT NULL ORDER BY p.brand_id, a.created_at DESC, a.id DESC;
    SQL
  end

  def down
    execute "DELETE FROM active_storage_attachments WHERE record_type = 'Brand' AND name = 'logo'"
    remove_reference :products, :brand, foreign_key: true
    drop_table :brands
  end
end
