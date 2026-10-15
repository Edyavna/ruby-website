class StorePagesController < ApplicationController
  def menu
  end

  def favorites
    ids = Array(params[:ids]).first(500).map(&:to_s).select { |id| id.match?(/\A\d+\z/) }
    @products = current_store.products.where(status: %w[published archived], id: ids)
      .with_attached_images.with_attached_image.index_by { |product| product.id.to_s }
    @products = ids.uniq.reverse.filter_map { |id| @products[id] }
    if params[:fragment] == "1"
      render partial: "store_pages/favorite_products", locals: { products: @products }
    end
  end

  def about
  end

  def sync_favorites
    count_ids = current_store.products.where(status: %w[published archived], id: Array(params[:count_ids]).first(500).map(&:to_s).select { |id| id.match?(/\A\d+\z/) }).pluck(:id)
    if admin_signed_in?
      return render json: { counts: count_ids.index_with { |id| ProductLike.where(product_id: id).count }, selected: [] }
    end

    ids = Array(params[:ids]).first(500).map(&:to_s).select { |id| id.match?(/\A\d+\z/) }
    key = cookies.permanent.signed[favorites_cookie_name]
    key ||= cookies.permanent.signed[:favorites_visitor] if current_store.legacy_browser_state?
    unless key
      key = SecureRandom.hex(16)
    end
    cookies.permanent.signed[favorites_cookie_name] = { value: key, httponly: true, same_site: :lax, secure: request.ssl? }
    ProductLike.transaction do
      product_ids = current_store.products.where(status: %w[published archived], id: ids).pluck(:id)
      ProductLike.where(visitor_key: key, product_id: current_store.products.select(:id)).where.not(product_id: product_ids).delete_all
      rows = product_ids.map { |id| { product_id: id, visitor_key: key, created_at: Time.current } }
      ProductLike.insert_all(rows, unique_by: [:visitor_key, :product_id]) if rows.any?
    end
    if count_ids.any?
      counts = ProductLike.where(product_id: count_ids).group(:product_id).count
      render json: { counts: count_ids.index_with { |id| counts.fetch(id, 0) }, selected: ProductLike.where(visitor_key: key, product_id: count_ids).pluck(:product_id) }
    else
      head :no_content
    end
  end

  def archive
    @products = current_store.products.archived.order(updated_at: :desc)
      .with_attached_images.with_attached_image
  end

  def archived_product
    @product = current_store.products.archived.find(params[:id])
    ProductView.record(@product, session) unless admin_signed_in? || request.headers["Sec-Purpose"].to_s.include?("prefetch")
    render "products/show"
  end
end
