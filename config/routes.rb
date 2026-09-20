Rails.application.routes.draw do
  root "catalog#index"
  resources :products, only: :show

  namespace :admin do
    resources :products
    root "products#index"
  end

  # TODO: add admin authentication before exposing /admin in production.
end
