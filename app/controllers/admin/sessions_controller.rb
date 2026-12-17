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
        session[:admin_session_version] = admin_user.session_version
        session[:admin_password_fingerprint] = Digest::SHA256.hexdigest(admin_user.password_digest)
        session[:admin_expires_at] = 12.hours.from_now.to_i
        destination = safe_admin_return?(return_to) ? return_to : admin_root_path
        redirect_to destination, notice: "Вы вошли в админ-панель."
      else
        flash.now[:alert] = "Неверный email или пароль."
        render :new, status: :unprocessable_entity
      end
    end

    def destroy
      current_admin_user&.increment!(:session_version)
      reset_session
      redirect_to root_path, notice: "Вы вышли из админ-панели."
    end

    private

    def safe_admin_return?(target)
      path = target.to_s.split("?", 2).first
      path&.match?(%r{\A#{Regexp.escape(store_base_path)}/admin(?:/[a-zA-Z0-9_-]+)*/?\z}) &&
        !target.match?(/[[:cntrl:]]/)
    end

    def redirect_authenticated_admin
      redirect_to admin_root_path, notice: "Вы уже вошли в админ-панель." if admin_signed_in?
    end
  end
end
