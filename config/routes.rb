Rails.application.routes.draw do
  # Keep positional helpers such as product_path(product) bound to :id outside requests.
  default_url_options path_params: { store_slug: nil }

  get "up", to: "rails/health#show", as: :rails_health_check
  scope "(/s/:store_slug)", store_slug: /[a-z0-9]+(?:-[a-z0-9]+)*/ do
    root "catalog#index"
    resources :products, only: :show
    get "cart", to: "cart#index", as: :cart
    get "cart/items", to: "cart#items", as: :cart_items
    post "cart/checkout", to: "cart#checkout", as: :cart_checkout
    get "menu", to: "store_pages#menu", as: :store_menu
    get "favorites", to: "store_pages#favorites", as: :favorites
    post "favorites/sync", to: "store_pages#sync_favorites", as: :sync_favorites
    get "about", to: "store_pages#about", as: :about
    get "archive", to: "store_pages#archive", as: :archive
    get "archive/:id", to: "store_pages#archived_product", as: :archived_product

    namespace :admin do
      resource :banner, only: %i[edit update], controller: "banners"
      get "menu", to: "statistics#menu", as: :menu
      get "statistics", to: "statistics#index", as: :statistics
      get "login", to: "sessions#new", as: :login
      post "login", to: "sessions#create"
      delete "logout", to: "sessions#destroy", as: :logout

      resources :brands, only: %i[new edit create update destroy]
      resources :products do
        member do
          patch :publish
          patch :archive
          delete :delete_image
          delete :delete_brand_logo
        end
      end
      root "products#index"
    end
  end
end
