class AddHiddenToBanners < ActiveRecord::Migration[8.1]
  def change
    add_column :banners, :hidden, :boolean, default: false, null: false
  end
end
