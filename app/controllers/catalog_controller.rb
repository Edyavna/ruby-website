class CatalogController < ApplicationController
  PER_PAGE = 24

  def index
    @banner = current_store.banner || current_store.build_banner
    @categories = current_store.categories.order(:name)
    @available_sizes = Product::SIZE_OPTIONS
    @selected_sizes = filter_values(params[:sizes].presence || params[:size]) & @available_sizes
    @available_colors = current_store.products.visible.reorder(:color).where.not(color: [nil, ""]).distinct.pluck(:color)
    @selected_colors = filter_values(params[:colors]) & @available_colors
    @min_price = price_parameter(:min_price)
    @max_price = price_parameter(:max_price)
    @min_price, @max_price = @max_price, @min_price if @min_price && @max_price && @min_price > @max_price
    @price_limit = [current_store.products.visible.maximum(:price).to_f.ceil, @min_price.to_f.ceil, @max_price.to_f.ceil, 1].max
    @search_query = Product.normalize_search_query(params[:q])
    @featured_product = current_store.products.visible.joins(:images_attachments).first || current_store.products.visible.joins(:image_attachment).first
    @products = current_store.products.visible
                        .search(@search_query)
                        .includes(:category)
                        .in_category(params[:category_id])
                        .with_sizes(@selected_sizes)
                        .with_colors(@selected_colors)
                        .above_price(@min_price)
                        .under_price(@max_price)

    @products = case params[:sort]
                when "price_asc" then @products.reorder(price: :asc, id: :desc)
                when "price_desc" then @products.reorder(price: :desc, id: :desc)
                else @products.reorder(created_at: :desc, id: :desc)
                end
    @total_products = @products.count
    @total_pages = [(@total_products.to_f / PER_PAGE).ceil, 1].max
    requested_page = params[:page].is_a?(String) && params[:page].match?(/\A\d{1,12}\z/) ? params[:page].to_i : 1
    @page = requested_page.clamp(1, @total_pages)
    @products = @products.limit(PER_PAGE).offset((@page - 1) * PER_PAGE)
                         .with_attached_images.with_attached_image
  end

  private

  def filter_values(value)
    return [value] if value.is_a?(String)
    return value.grep(String) if value.is_a?(Array)

    []
  end

  def price_parameter(key)
    value = params[key]
    return unless value.is_a?(String) && value.match?(/\A\d+(?:\.\d{1,2})?\z/)

    [value.to_d, 999_999.99.to_d].min
  end
end

