class AddBrandNameToProducts < ActiveRecord::Migration[8.0]
  def change
    add_column :products, :brand_name, :string, limit: 80
  end
end
