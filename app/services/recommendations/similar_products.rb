module Recommendations
  class SimilarProducts
    def initialize(store:, product:)
      @store = store
      @product = product
    end

    def call(limit: 8)
      return [] unless @product.store_id == @store.id && @product.published?

      candidates = @store.products.published.where(category_id: @product.category_id)
        .where.not(id: @product.id).where("products.quantity > 0")
        .preload(:product_variants)

      best = candidates.find_each.lazy.select(&:in_stock?).min_by(limit) do |candidate|
        [-score(candidate), -candidate.created_at.to_f, -candidate.id]
      end

      # Load photos only for the cards we actually render.
      ActiveRecord::Associations::Preloader.new(
        records: best, associations: { images_attachments: :blob, image_attachment: :blob }
      ).call
      best
    end

    private

    def score(candidate)
      points = 0
      points += 35 if @product.brand_id && @product.brand_id == candidate.brand_id
      points += 15 if @product.color.present? && @product.color.strip.casecmp?(candidate.color.to_s.strip)
      points += 10 if @product.quality_category_id && @product.quality_category_id == candidate.quality_category_id

      low, high = [@product.price, candidate.price].minmax
      points += 30.0 * low.to_f / high.to_f if low.positive?

      sizes = candidate.available_sizes
      original = @original_sizes ||= @product.available_sizes
      union = original | sizes
      points += 10.0 * (original & sizes).length / union.length if union.any?
      points
    end
  end
end
