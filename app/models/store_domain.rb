require "ipaddr"

class StoreDomain < ApplicationRecord
  belongs_to :store
  normalizes :hostname, with: ->(value) { value.to_s.strip.downcase.delete_suffix(".").delete_prefix("[").delete_suffix("]") }
  validates :hostname, presence: true, uniqueness: true, length: { maximum: 253 }
  validate :hostname_format

  private

  def hostname_format
    return if hostname.blank?
    return if hostname == "localhost"
    begin
      IPAddr.new(hostname)
      return unless hostname.include?("/")
    rescue IPAddr::InvalidAddressError
      # Domain names are stored without scheme, port, path or wildcards.
    end
    valid = hostname.to_s.split(".").all? { |part| part.match?(/\A[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\z/) }
    errors.add(:hostname, "должен быть доменом без протокола и пути") unless valid && hostname.to_s.include?(".")
  end
end
