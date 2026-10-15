module Admin
  class StoreSettingsController < BaseController
    before_action :require_store_owner

    def edit
      @store = current_store
    end

    def update
      @store = current_store
      attributes = params.require(:store).permit(:name, :telegram_username, :about_text, :logo, :remove_logo,
        theme_settings: Store::THEME_KEYS)
      remove_logo = attributes.delete(:remove_logo) == "1"
      attributes.delete(:logo) if attributes[:logo].blank?
      if attributes[:theme_settings]
        attributes[:theme_settings] = attributes[:theme_settings].to_h.reject { |_key, value| value.blank? }
      end
      if @store.update(attributes)
        @store.logo.purge if remove_logo && !attributes[:logo]
        redirect_to edit_admin_store_settings_path, notice: "Настройки магазина сохранены."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    private

    def require_store_owner
      head :forbidden unless current_store.store_memberships.owner.exists?(admin_user_id: current_admin_user.id)
    end
  end
end
