Rails.application.routes.draw do
  root "catalog#index"
  resources :products, only: :show
  get "menu", to: "store_pages#menu", as: :store_menu
  get "favorites", to: "store_pages#favorites", as: :favorites
  get "about", to: "store_pages#about", as: :about
  get "archive", to: "store_pages#archive", as: :archive
  get "archive/:id", to: "store_pages#archived_product", as: :archived_product

  namespace :admin do
    get "login", to: "sessions#new", as: :login
    post "login", to: "sessions#create"
    delete "logout", to: "sessions#destroy", as: :logout

    resources :products do
      member do
        patch :publish
        patch :archive
        delete :delete_image
      end
    end
    root "products#index"
  end
end
