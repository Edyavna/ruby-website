class CreateProductLikes < ActiveRecord::Migration[8.0]
  def change
    create_table :product_likes do |t|
      t.references :product, null: false, foreign_key: true
      t.string :visitor_key, null: false
      t.datetime :created_at, null: false
    end
    add_index :product_likes, [:visitor_key, :product_id], unique: true
    add_index :product_likes, :created_at
  end
end
