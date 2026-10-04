class QualityCategory < ApplicationRecord
  DEFAULT_NAMES = ["Новое", "Отличное состояние", "Хорошее", "Б/у"].freeze

  has_many :products, dependent: :restrict_with_error
  normalizes :name, with: ->(value) { value.strip.gsub(/\s+/, " ") }
  validates :name, presence: true, length: { maximum: 80 }, uniqueness: { case_sensitive: false }
  scope :ordered, -> { order(:position, :name) }
end
