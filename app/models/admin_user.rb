class AdminUser < ApplicationRecord
  has_many :store_memberships, dependent: :destroy
  has_many :stores, through: :store_memberships

  has_secure_password

  before_validation :normalize_email

  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 12 }, if: -> { password.present? }

  private

  def normalize_email
    self.email = email.to_s.strip.downcase
  end
end
