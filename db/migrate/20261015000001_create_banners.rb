class CreateBanners < ActiveRecord::Migration[8.1]
  def change
    create_table :banners do |t|
      t.string :eyebrow, default: "Новая коллекция", null: false
      t.text :title, default: "Вещи,\nкоторые\nне меняются", null: false
      t.text :description, default: "Спокойные силуэты. Продуманные детали.\nНовая классика на каждый день.", null: false
      t.string :button_text, default: "Смотреть коллекцию", null: false
      t.string :caption, default: "Новая классика", null: false
      t.timestamps
    end

    create_table :banner_slides do |t|
      t.references :banner, null: false, foreign_key: true
      t.integer :position, default: 0, null: false
      t.string :alt, default: "", null: false
      t.float :crop_x, default: 50, null: false
      t.float :crop_y, default: 50, null: false
      t.float :zoom, default: 1, null: false
      t.timestamps
    end
  end
end
