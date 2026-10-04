module Admin::BrandsHelper
  def brand_select_options(product)
    brands = Brand.order(:name).with_attached_logo.to_a
    counts = Product.where(brand_id: brands.map(&:id)).group(:brand_id).count
    brands.map do |brand|
      [brand.name, brand.id, {
        "data-logo-url" => (brand.logo.attached? ? rails_blob_path(brand.logo, only_path: true) : ""),
        "data-description" => brand.description.to_s,
        "data-edit-url" => edit_admin_brand_path(brand, return_product_id: product.persisted? ? product.id : "new", q: params[:q].presence),
        "data-update-url" => admin_brand_path(brand),
        "data-products-count" => counts.fetch(brand.id, 0)
      }]
    end
  end
end
