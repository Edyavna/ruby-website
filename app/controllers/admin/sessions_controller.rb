module Admin
  class SessionsController < ApplicationController
    rate_limit to: 10, within: 3.minutes, only: :create,
      with: -> { redirect_to admin_login_path, alert: "Слишком много попыток входа. Попробуйте через несколько минут." }

    before_action :redirect_authenticated_admin, only: %i[new create]

    def new
    end

    def create
      email = params.dig(:admin_login, :email).to_s.strip.downcase
      password = params.dig(:admin_login, :password).to_s
      admin_user = AdminUser.authenticate_by(email:, password:)

      if admin_user && current_store.store_memberships.exists?(admin_user_id: admin_user.id)
        return_to = session[:admin_return_to]
        reset_session
        session[:admin_user_id] = admin_user.id
        destination = return_to.to_s.start_with?("/admin/") && !return_to.to_s.start_with?("//") ? return_to : admin_root_path
        redirect_to destination, notice: "Вы вошли в админ-панель."
      else
        flash.now[:alert] = "Неверный email или пароль."
        render :new, status: :unprocessable_entity
      end
    end

    def destroy
      reset_session
      redirect_to root_path, notice: "Вы вышли из админ-панели."
    end

    private

    def redirect_authenticated_admin
      redirect_to admin_root_path, notice: "Вы уже вошли в админ-панель." if admin_signed_in?
    end
  end
end
