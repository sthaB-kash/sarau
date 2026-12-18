Rails.application.routes.draw do
  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  get "up" => "rails/health#show", as: :rails_health_check

  # Reveal whether the database and PostGIS are usable: 200 if they are, otherwise 503.
  resource :health, only: :show, controller: "health"

  # Active Storage's own routes are switched off (config.active_storage.draw_routes)
  # because its direct-upload endpoint is open to everyone. Only the local disk
  # service needs routes, so phones can upload in development and tests.
  unless Rails.env.production?
    scope ActiveStorage.routes_prefix do
      get "/disk/:encoded_key/*filename" => "active_storage/disk#show", as: :rails_disk_service
      put "/disk/:encoded_token" => "active_storage/disk#update", as: :update_rails_disk_service
    end
  end

  # Signed-in upload endpoint (JSON). Photos are processed in the background and
  # served from the CDN; see PhotosController.
  resources :photos, only: %i[show create destroy] do
    resource :processing, only: :create, module: :photos
  end

  namespace :api, defaults: { format: :json } do
    namespace :v1 do
      resource :search, only: :show
    end
  end

  # "/" picks a language and redirects. Every public page lives under /ne or /en,
  # so a CDN never serves one language to someone who asked for the other.
  root "locale_redirects#show"

  scope "/:locale", locale: /ne|en/ do
    get "/", to: "home#show", as: :home

    resource :verification, only: %i[new create]
    resource :session, only: %i[new create destroy]

    resources :listings, only: %i[show new create]
  end
end
