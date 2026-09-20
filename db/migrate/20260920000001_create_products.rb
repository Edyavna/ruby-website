class CreateProducts < ActiveRecord::Migration[8.0]
  def change
    create_table :products do |t|
      t.string :name, null: false
      t.text :description
      t.string :color
      t.decimal :price, precision: 10, scale: 2, null: false
      t.string :sizes, array: true, default: [], null: false
      t.integer :status, null: false, default: 0
      t.references :category, foreign_key: true
      t.timestamps
    end
    add_index :products, :status
    add_index :products, :price
  end
end
