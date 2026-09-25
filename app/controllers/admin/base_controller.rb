module Admin
  class BaseController < ApplicationController
    before_action :require_admin_user

    private

    def require_admin_user
      return if admin_signed_in?

      session[:admin_return_to] = request.fullpath if request.get?
      redirect_to admin_login_path, alert: "Войдите, чтобы открыть админ-панель."
    end
  end
end
