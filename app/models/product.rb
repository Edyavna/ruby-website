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
  has_many :product_variants, dependent: :destroy, inverse_of: :product, autosave: true
  before_validation :apply_variant_quantities
  validates_associated :product_variants
  attr_reader :variant_quantities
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
  scope :with_size, ->(size) { with_sizes([size]) if size.present? }

  scope :with_sizes, ->(sizes) {
    if sizes.present?
      where("EXISTS (SELECT 1 FROM product_variants v WHERE v.product_id = products.id AND v.size IN (?) AND v.quantity > 0) OR (NOT EXISTS (SELECT 1 FROM product_variants v WHERE v.product_id = products.id) AND products.quantity > 0 AND products.sizes && ARRAY[?]::varchar[])", sizes, sizes)
    end
  }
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

  def variant_quantities=(values)
    @variant_quantities = values.to_h.transform_keys { |key| key.to_s == "_none" ? "" : key.to_s }
  end

  def size_stock
    variants = product_variants.reject(&:marked_for_destruction?)
    variants.any? ? variants.to_h { |variant| [variant.size, variant.quantity] } : nil
  end

  def in_stock?
    stock = size_stock
    stock ? stock.values.any?(&:positive?) : quantity.positive?
  end

  def available_sizes
    stock = size_stock
    return quantity.positive? ? sizes : [] unless stock

    stock.filter_map { |size, count| size if size.present? && count.positive? }
  end

  def stock_for(size)
    stock = size_stock
    stock ? stock.fetch(size.to_s, 0) : quantity
  end

  private def apply_variant_quantities
    if @variant_quantities
      entries = @variant_quantities.reject { |_size, count| count.to_s.blank? }
      if entries.empty?
        errors.add(:base, "Укажите остаток хотя бы одного размера или товара без размера.")
        return
      end
      if entries.key?("") && entries.keys.any?(&:present?)
        errors.add(:base, "Выберите размеры или товар без размера, но не оба варианта.")
        return
      end
      unless entries.all? { |size, count| size.length <= 30 && count.to_s.match?(/\A\d{1,5}\z/) }
        errors.add(:base, "Остатки размеров должны быть целыми числами от 0 до 99999.")
        return
      end
      product_variants.each { |variant| variant.mark_for_destruction unless entries.key?(variant.size) }
      entries.each do |size, count|
        variant = product_variants.find { |item| item.size == size } || product_variants.build(size: size)
        variant.quantity = count.to_i
      end
    end
    variants = product_variants.reject(&:marked_for_destruction?)
    if variants.any?
      self.sizes = variants.map(&:size).reject(&:blank?)
      self.quantity = variants.sum { |variant| variant.quantity.to_i }
    end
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





