module Admin
  class BannersController < BaseController
    before_action :set_banner

    def edit
    end

    def update
      if @banner.update(banner_params)
        redirect_to edit_admin_banner_path, notice: "Баннер сохранён. Изменения уже видны на главной."
      else
        flash.now[:alert] = "Не удалось сохранить баннер. Проверьте поля; новые файлы при необходимости выберите повторно."
        render :edit, status: :unprocessable_entity
      end
    end

    private

    def set_banner
      @banner = Banner.includes(slides: { image_attachment: :blob }).find_by(id: 1) || Banner.new(id: 1)
    end

    def banner_params
      attributes = params.require(:banner)
      slides = attributes[:slides_attributes]
      # Rails filters nested collection parameters by numeric keys. Normalize keys
      # from already-open editors too, then apply the same field allowlist.
      if slides.is_a?(ActionController::Parameters) || slides.is_a?(Array)
        rows = slides.is_a?(Array) ? slides : slides.values
        attributes[:slides_attributes] = rows.each_with_index.to_h { |row, index| [index.to_s, row] }
      end
      permitted = attributes.permit(:eyebrow, :title, :description, :button_text, :caption,
        slides_attributes: [:id, :image, :alt, :position, :crop_x, :crop_y, :zoom, :_destroy])
      permitted[:slides_attributes]&.each_value do |attributes|
        attributes.delete(:image) if attributes[:image].blank?
      end
      permitted
    end
  end
end
