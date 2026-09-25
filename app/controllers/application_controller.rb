class ApplicationController < ActionController::Base
  helper_method :current_admin_user, :admin_signed_in?

  private

  def current_admin_user
    return @current_admin_user if defined?(@current_admin_user)

    @current_admin_user = AdminUser.find_by(id: session[:admin_user_id])
  end

  def admin_signed_in?
    current_admin_user.present?
  end
end
