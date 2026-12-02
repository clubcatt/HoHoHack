Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  root "leaderboard#index"
  get "/about", to: "leaderboard#about", as: :about
  get "/social-banner.png", to: "leaderboard#social_banner", as: :social_banner

  resources :wishes, only: [:show, :new, :create, :update, :destroy] do
    member do
      patch :update_status
      post :toggle_favorite
    end
  end

  resources :gifts, only: [:index, :show, :new, :create, :edit, :update, :destroy] do
    member do
      post :toggle_like
    end
  end

  resource :account, only: [:show, :update], controller: "accounts"

  # Auth & Sessions (Discord OAuth2 + Development User Switcher)
  get "/auth/discord", to: "sessions#discord_authorize", as: :discord_login
  get "/auth/discord/callback", to: "sessions#discord_callback", as: :discord_callback
  post "/sessions/dev_login", to: "sessions#dev_login", as: :dev_login
  delete "/logout", to: "sessions#destroy", as: :logout
end
