class AddQuantityToProducts < ActiveRecord::Migration[8.1]
  def change
    add_column :products, :quantity, :integer, default: 1, null: false
    add_check_constraint :products, "quantity >= 0 AND quantity <= 99999", name: "products_quantity_range"
  end
end
