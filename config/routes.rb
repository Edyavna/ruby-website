Rails.application.routes.draw do
  root "catalog#index"
  resources :products, only: :show

  namespace :admin do
    resources :products do
      member do
        patch :publish
        patch :archive
        delete :delete_image
      end
    end
    root "products#index"
  end

  # TODO: add admin authentication before exposing /admin in production.
end
