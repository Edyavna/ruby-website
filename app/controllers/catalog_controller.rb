class CatalogController < ApplicationController
  def index
    @categories = Category.order(:name)
    @available_sizes = Product::SIZE_OPTIONS
    @products = Product.visible
                        .in_category(params[:category_id])
                        .with_size(params[:size].presence)
                        .under_price(params[:max_price].presence)

    @products = case params[:sort]
                when "price_asc" then @products.reorder(price: :asc)
                when "price_desc" then @products.reorder(price: :desc)
                else @products
                end
  end
end

