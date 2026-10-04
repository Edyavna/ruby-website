class CreateQualityCategories < ActiveRecord::Migration[8.0]
  def up
    create_table :quality_categories do |t|
      t.string :name, null: false, limit: 80
      t.integer :position, null: false, default: 100
      t.timestamps
    end
    add_index :quality_categories, "lower(name)", unique: true, name: "index_quality_categories_on_lower_name"
    add_reference :products, :quality_category, foreign_key: true
    execute <<~SQL
      INSERT INTO quality_categories (name, position, created_at, updated_at)
      VALUES
        ('Новое', 0, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
        ('Отличное состояние', 1, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
        ('Хорошее', 2, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP),
        ('Б/у', 3, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
    SQL
  end

  def down
    remove_reference :products, :quality_category, foreign_key: true
    drop_table :quality_categories
  end
end
