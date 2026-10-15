class StoreMembership < ApplicationRecord
  belongs_to :store
  belongs_to :admin_user
  enum :role, { owner: 0, admin: 1 }, default: :admin
  validates :admin_user_id, uniqueness: { scope: :store_id }
end
