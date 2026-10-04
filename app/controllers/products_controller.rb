class ProductsController < ApplicationController
  def show
    @product = Product.visible.find(params[:id])
    ProductView.record(@product, session) unless admin_signed_in? || request.headers["Sec-Purpose"].to_s.include?("prefetch")
  end
end
