class CreateProductVariants < ActiveRecord::Migration[8.0]
  def up
    create_table :product_variants do |t|
      t.references :product, null: false, foreign_key: true
      t.string :size, null: false, default: ""
      t.integer :quantity, null: false, default: 0
      t.timestamps
    end
    add_index :product_variants, [:product_id, :size], unique: true
    add_check_constraint :product_variants, "quantity >= 0 AND quantity <= 99999", name: "variant_quantity_range"
    execute <<~SQL
      INSERT INTO product_variants (product_id, size, quantity, created_at, updated_at)
      SELECT id, COALESCE(sizes[1], ''), quantity, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
      FROM products WHERE cardinality(sizes) <= 1
    SQL
  end

  def down
    drop_table :product_variants
  end
end
