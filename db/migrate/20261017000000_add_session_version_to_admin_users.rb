class AddSessionVersionToAdminUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :admin_users, :session_version, :bigint, null: false, default: 0
  end
end
