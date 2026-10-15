module Admin
  class BrandsController < BaseController
    before_action :set_brand, only: %i[edit update destroy]
    before_action :set_return_product

    def new
      @brand = current_store.brands.build
      render :edit
    end

    def edit
    end

    def create
      @brand = current_store.brands.build
      save_brand
    end

    def update
      save_brand
    end

    def destroy
      @brand.destroy!
      respond_to do |format|
        format.json { render json: { deleted: true } }
        format.html { redirect_to @return_path, notice: "Бренд удалён. Товары сохранены без бренда." }
      end
    end

    private

    def set_return_product
      @return_product_id = params[:return_product_id].to_s
      @return_query = Product.normalize_search_query(params[:q]).presence
      @return_path = if @return_product_id == "new"
        new_admin_product_path(q: @return_query)
      elsif (product = current_store.products.find_by(id: @return_product_id))
        edit_admin_product_path(product, q: @return_query)
      else
        @return_product_id = nil
        admin_products_path(q: @return_query)
      end
    end

    def set_brand
      @brand = current_store.brands.find(params[:id])
    end

    def save_brand
      attributes = params.require(:brand).permit(:name, :description, :logo, :remove_logo)
      remove_logo = attributes.delete(:remove_logo) == "1"
      attributes.delete(:logo) if attributes[:logo].blank?
      @brand.assign_attributes(attributes)

      if @brand.save
        @brand.logo.purge if remove_logo && !attributes.key?(:logo)
        respond_to do |format|
          format.json { render json: brand_data, status: action_name == "create" ? :created : :ok }
          format.html { redirect_to (@return_product_id.present? ? @return_path : edit_admin_brand_path(@brand)), notice: "Бренд сохранён." }
        end
      else
        respond_to do |format|
          format.json { render json: { errors: @brand.errors.full_messages }, status: :unprocessable_entity }
          format.html { render :edit, status: :unprocessable_entity }
        end
      end
    end

    def brand_data
      {
        id: @brand.id,
        name: @brand.name,
        description: @brand.description.to_s,
        logo_url: @brand.logo.attached? ? rails_blob_path(@brand.logo, only_path: true) : "",
        edit_url: edit_admin_brand_path(@brand, return_product_id: @return_product_id.presence, q: @return_query),
        update_url: admin_brand_path(@brand),
        products_count: @brand.products.count
      }
    end
  end
end
