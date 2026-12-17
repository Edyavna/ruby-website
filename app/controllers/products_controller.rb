class ProductsController < ApplicationController
  def show
    @product = current_store.products.visible.find(params[:id])
    @similar_products = Recommendations::SimilarProducts.new(store: current_store, product: @product).call
    ProductView.record(@product, session) unless admin_signed_in? || request.headers["Sec-Purpose"].to_s.include?("prefetch")
  end
end
