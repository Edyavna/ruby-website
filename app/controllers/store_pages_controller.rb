class StorePagesController < ApplicationController
  def menu
  end

  def favorites
  end

  def about
  end

  def archive
    @products = Product.archived.order(updated_at: :desc)
      .with_attached_images.with_attached_image
  end

  def archived_product
    @product = Product.archived.find(params[:id])
    render "products/show"
  end
end
