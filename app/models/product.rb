class Product < ApplicationRecord
  STATUS_LABELS = { draft: "Черновик", published: "На витрине", archived: "В архиве" }.freeze
  SIZE_OPTIONS = %w[XS S M L XL XXL].freeze
  IMAGE_CONTENT_TYPES = %w[image/jpeg image/png image/webp].freeze
  SEARCH_QUERY_LIMIT = 200

  belongs_to :category
  has_one_attached :image
  has_many_attached :images

  enum :status, { draft: 0, published: 1, archived: 2 }, default: :draft

  validates :name, :price, :category, presence: true
  validates :name, length: { maximum: 120 }
  validates :description, length: { maximum: 2_000 }, allow_blank: true
  validates :color, length: { maximum: 50 }, allow_blank: true
  validates :price, numericality: { greater_than_or_equal_to: 0, less_than: 1_000_000 }
  validate :validate_attached_images

  scope :visible, -> { published.order(created_at: :desc) }
  scope :in_category, ->(category_id) { where(category_id:) if category_id.present? }
  scope :under_price, ->(max_price) { where(price: ..max_price) if max_price.present? }
  scope :with_size, ->(size) { where("sizes @> ARRAY[?]::varchar[]", size) if size.present? }

  scope :with_sizes, ->(sizes) { where("sizes && ARRAY[?]::varchar[]", sizes) if sizes.present? }
  scope :with_colors, ->(colors) { where(color: colors) if colors.present? }
  scope :above_price, ->(min_price) { where(price: min_price..) if min_price.present? }

  def self.normalize_search_query(query)
    query.is_a?(String) ? query.first(SEARCH_QUERY_LIMIT).split.join(" ") : ""
  end

  def self.search(query)
    terms = normalize_search_query(query).tr("Ёё", "Ее").split.uniq
    return all if terms.empty?

    # Bind values and escape LIKE wildcards so user input always remains literal.
    terms.reduce(left_outer_joins(:category)) do |results, term|
      results.where(
        "translate(concat_ws(' ', products.name, products.color, products.description, categories.name), 'Ёё', 'Ее') ILIKE ?",
        "%#{sanitize_sql_like(term)}%"
      )
    end
  end

  def sizes=(value)
    values = Array(value).flat_map { |item| item.to_s.split(/[\s,]+/) }
    super(values.reject(&:blank?).uniq)
  end

  def status_label
    STATUS_LABELS.fetch(status.to_sym)
  end


  def validate_attached_images
    blobs = images.blobs + (image.attached? ? [image.blob] : [])
    blobs.each do |blob|
      errors.add(:images, "имеют недопустимый формат (разрешены JPG, PNG и WEBP)") unless IMAGE_CONTENT_TYPES.include?(blob.content_type)
      errors.add(:images, "не должны превышать 10 МБ каждая") if blob.byte_size > 10.megabytes
    end
  end
  def gallery_attachments
    images.attachments.select(&:persisted?) + (image.attached? && image.attachment.persisted? ? [image.attachment] : [])
  end
end





