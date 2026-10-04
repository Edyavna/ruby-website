class CreateProductViews < ActiveRecord::Migration[8.0]
  def change
    create_table :product_views do |t|
      t.references :product, null: false, foreign_key: true
      t.string :visitor_key, null: false
      t.datetime :created_at, null: false
    end
    add_index :product_views, :created_at
    add_index :product_views, [:product_id, :created_at]
  end
end
