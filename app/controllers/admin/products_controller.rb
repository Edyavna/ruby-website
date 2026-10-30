module Admin
  class ProductsController < BaseController
    before_action :set_product, only: %i[show edit update destroy publish archive delete_image delete_brand_logo]

    def index
      @search_query = Product.normalize_search_query(params[:q])
      @products = current_store.products.search(@search_query).includes(:category).order(created_at: :desc)
    end

    def show; end

    def new
      @product = current_store.products.build(status: :draft)
    end

    def create
      @product = current_store.products.build(product_params)
      assign_category_from_form
      assign_quality_category_from_form
      if @product.save
        redirect_to products_list_path, notice: "Товар сохранён."
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit; end

    def update
      @product.assign_attributes(product_params)
      assign_category_from_form
      assign_quality_category_from_form
      if @product.save
        redirect_to products_list_path, notice: "Товар обновлён."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def publish
      @product.update!(status: :published)
      redirect_to products_list_path, notice: "Товар опубликован на витрине."
    end

    def archive
      @product.update!(status: :archived)
      redirect_to products_list_path, notice: "Товар отправлен в архив."
    end

    def destroy
      @product.destroy!
      redirect_to products_list_path, notice: "Товар удалён."
    end

    def delete_image
      if params[:attachment_id].present?
        @product.images.attachments.find(params[:attachment_id]).purge
      elsif @product.image.attached?
        @product.image.purge
      end
      redirect_to edit_admin_product_path(@product, q: Product.normalize_search_query(params[:q]).presence), notice: "Изображение удалено."
    rescue ActiveRecord::RecordNotFound
      redirect_to edit_admin_product_path(@product, q: Product.normalize_search_query(params[:q]).presence), alert: "Изображение уже удалено."
    end

    def delete_brand_logo
      @product.brand.logo.purge if @product.brand&.logo&.attached?
      @product.brand_logo.purge if @product.brand_logo.attached?
      redirect_to edit_admin_product_path(@product, q: Product.normalize_search_query(params[:q]).presence), notice: "Логотип бренда удалён."
    end

    private

    def products_list_path
      admin_products_path(q: Product.normalize_search_query(params[:q]).presence)
    end

    def set_product
      @product = current_store.products.find(params[:id])
    end

    def product_params
      permitted = params.require(:product).permit(:name, :brand_id, :brand_name, :brand_logo, :description, :color, :price, :quantity, :status, :category_id, :quality_category_id, :image, images: [], sizes: [], variant_quantities: {})
      if params.dig(:product, :new_variant_size).present?
        permitted[:variant_quantities] ||= {}
        permitted[:variant_quantities][params.dig(:product, :new_variant_size).to_s.strip] = params.dig(:product, :new_variant_quantity).to_s
      end
      if permitted[:variant_quantities]&.values&.all?(&:blank?) && @product&.size_stock.nil? && @product&.persisted?
        permitted.delete(:variant_quantities)
      end
      new_brand_name = permitted[:brand_name].to_s.strip
      if new_brand_name.present?
        permitted.delete(:brand_id)
        permitted[:brand_name] = new_brand_name
      elsif permitted.key?(:brand_id)
        permitted.delete(:brand_name)
      end
      {
        category_id: current_store.categories,
        brand_id: current_store.brands,
        quality_category_id: current_store.quality_categories
      }.each do |attribute, scope|
        scope.find(permitted[attribute]) if permitted[attribute].present?
      end
      # Пустое поле загрузки не должно заменять уже сохранённые фотографии.
      uploaded_images = Array(permitted[:images]).select { |file| file.respond_to?(:original_filename) && file.original_filename.present? }
      if uploaded_images.empty?
        permitted.delete(:images)
      else
        permitted[:images] = uploaded_images
      end
      permitted.delete(:image) unless permitted[:image].respond_to?(:original_filename) && permitted[:image].original_filename.present?
      permitted.delete(:brand_logo) unless permitted[:brand_logo].respond_to?(:original_filename) && permitted[:brand_logo].original_filename.present?
      permitted
    end

    def assign_category_from_form
      category_name = params.dig(:product, :new_category_name).to_s.strip
      return if category_name.blank?
      @product.category = current_store.categories.find_or_create_by!(name: category_name)
    end

    def assign_quality_category_from_form
      name = params.dig(:product, :new_quality_category_name).to_s.strip.gsub(/\s+/, " ")
      return if name.blank?

      @product.quality_category = current_store.quality_categories.where("lower(name) = lower(?)", name).first || current_store.quality_categories.build(name: name)
    end
  end
end


