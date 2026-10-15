module StoreOwned
  extend ActiveSupport::Concern

  included do
    include StoreAttachmentOwnership
    belongs_to :store, default: -> { Current.store }
    validates :store, presence: true
  end
end
