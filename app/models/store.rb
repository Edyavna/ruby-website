class Store < ApplicationRecord
  include StoreAttachmentOwnership
  THEME_KEYS = %w[paper surface surface_soft ink muted line accent accent_hover].freeze

  enum :status, { active: 0, suspended: 1 }, default: :active
  has_many :store_domains, dependent: :destroy
  has_many :store_memberships, dependent: :destroy
  has_many :admin_users, through: :store_memberships
  has_many :products, dependent: :restrict_with_error
  has_many :categories, dependent: :restrict_with_error
  has_many :brands, dependent: :restrict_with_error
  has_many :quality_categories, dependent: :restrict_with_error
  has_one :banner, dependent: :destroy
  has_one_attached :logo

  normalizes :slug, with: ->(value) { value.to_s.strip.downcase }
  normalizes :telegram_username, with: ->(value) { value.to_s.strip.delete_prefix("@").presence }
  validates :name, presence: true, length: { maximum: 100 }
  validates :slug, presence: true, uniqueness: true, format: { with: /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/ }, length: { maximum: 63 }
  validates :telegram_username, format: { with: /\A[a-zA-Z0-9_]{5,32}\z/ }, allow_blank: true
  validates :about_text, length: { maximum: 5000 }
  validate :theme_colors
  validate :logo_format

  private

  def theme_colors
    unless theme_settings.is_a?(Hash) && theme_settings.all? { |key, value| THEME_KEYS.include?(key) && value.is_a?(String) && value.match?(/\A#[0-9a-fA-F]{6}\z/) }
      errors.add(:theme_settings, "должны содержать только разрешённые цвета в формате #RRGGBB")
    end
  end

  def logo_format
    return unless logo.attached?
    errors.add(:logo, "должен быть JPG, PNG или WEBP до 5 МБ") unless Product::IMAGE_CONTENT_TYPES.include?(logo.blob.content_type) && logo.blob.byte_size <= 5.megabytes
  end
end
