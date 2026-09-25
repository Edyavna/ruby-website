Rails.application.routes.draw do
  root "catalog#index"
  resources :products, only: :show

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
