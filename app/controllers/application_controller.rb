require "digest"

class ApplicationController < ActionController::Base
  around_action :with_current_store
  helper_method :current_admin_user, :admin_signed_in?, :current_store, :favorites_cookie_name

  private

  def with_current_store
    host = request.host.downcase.delete_suffix(".").delete_prefix("[").delete_suffix("]")
    @current_store = Store.active.joins(:store_domains).find_by!(store_domains: { hostname: host })
    unless controller_path.start_with?("admin/")
      path = Rails.root.join("app/views/stores", @current_store.slug)
      if StoreFrontend.installed?(@current_store.slug)
        @_lookup_context = ActionView::LookupContext.new([path.to_s], details_for_lookup, _prefixes)
      else
        prepend_view_path path
      end
    end
    Current.set(store: @current_store) { yield }
  end

  def current_store
    @current_store
  end

  def favorites_cookie_name
    "favorites_visitor_#{current_store.id}"
  end

  def current_admin_user
    return @current_admin_user if defined?(@current_admin_user)

    @current_admin_user = nil
    return unless session[:admin_session_version].is_a?(Integer)
    return unless session[:admin_expires_at].is_a?(Integer) && session[:admin_expires_at] > Time.current.to_i

    admin = current_store.admin_users.find_by(id: session[:admin_user_id])
    return unless admin && admin.session_version == session[:admin_session_version]
    return unless session[:admin_password_fingerprint] == Digest::SHA256.hexdigest(admin.password_digest)

    @current_admin_user = admin
  end

  def admin_signed_in?
    current_admin_user.present?
  end
end
