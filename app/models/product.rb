class Product < ApplicationRecord
  include StoreOwned
  STATUS_LABELS = { draft: "Черновик", published: "На витрине", archived: "В архиве" }.freeze
  SIZE_OPTIONS = %w[XS S M L XL XXL].freeze
  IMAGE_CONTENT_TYPES = %w[image/jpeg image/png image/webp].freeze
  SEARCH_QUERY_LIMIT = 200

  belongs_to :category
  belongs_to :brand, optional: true
  validates_associated :brand
  validates :brand, presence: true, if: -> { brand_id.present? }
  before_validation :resolve_brand
  after_save :share_brand_logo
  belongs_to :quality_category, optional: true
  validates :quality_category, presence: true, if: -> { quality_category_id.present? }
  validates_associated :quality_category
  has_many :product_views, dependent: :delete_all
  has_many :product_likes, dependent: :delete_all
  has_one_attached :image
  has_one_attached :brand_logo
  has_many_attached :images

  enum :status, { draft: 0, published: 1, archived: 2 }, default: :draft

  validates :name, :price, :category, presence: true
  validates :name, length: { maximum: 120 }
  validates :description, length: { maximum: 2_000 }, allow_blank: true
  validates :color, length: { maximum: 50 }, allow_blank: true
  normalizes :brand_name, with: ->(value) { value.strip.gsub(/\s+/, " ").presence }
  validates :brand_name, length: { maximum: 80 }, allow_blank: true
  validates :brand_name, presence: { message: "нужно указать при загрузке логотипа" }, if: -> { brand_logo.attached? && (brand_id.present? || attachment_changes["brand_logo"].present?) }
  validates :price, numericality: { greater_than_or_equal_to: 0, less_than: 1_000_000 }
  validates :quantity, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 99_999 }
  validate :validate_attached_images
  validate :validate_brand_logo
  validate :related_records_belong_to_store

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
        "translate(concat_ws(' ', products.name, products.brand_name, products.color, products.description, categories.name), 'Ёё', 'Ее') ILIKE ?",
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

  def validate_brand_logo
    return unless brand_logo.attached?

    errors.add(:brand_logo, "должен быть в формате JPG, PNG или WEBP") unless IMAGE_CONTENT_TYPES.include?(brand_logo.blob.content_type)
    errors.add(:brand_logo, "не должен превышать 5 МБ") if brand_logo.blob.byte_size > 5.megabytes
  end

  def display_brand_logo
    brand ? brand.logo : brand_logo
  end

  def resolve_brand
    return unless store
    if brand_id_changed?
      self.brand_name = brand&.name
    elsif brand_name_changed?
      self.brand = brand_name.present? ? (store.brands.where("lower(name) = lower(?)", brand_name).first || store.brands.build(name: brand_name)) : nil
    elsif brand
      self.brand_name = brand.name
    end
    self.brand_name = brand.name if brand
  end

  def share_brand_logo
    if !brand && saved_change_to_brand_id? && brand_logo.attached?
      brand_logo.detach
      return
    end
    return unless brand && attachment_changes["brand_logo"].present? && brand_logo.attached?

    brand.logo.attach(brand_logo.blob)
  end

  def related_records_belong_to_store
    { category: category, brand: brand, quality_category: quality_category }.each do |name, record|
      errors.add(name, "принадлежит другому магазину") if record && record.store_id != store_id
    end
  end
end





