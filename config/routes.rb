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
    get "terms", to: "pages#show", page: "terms", as: :terms_page
    get "privacy", to: "pages#show", page: "privacy", as: :privacy_page
    get "safety", to: "pages#show", page: "safety", as: :safety_page
    end
  end

  # Staff only, English only, never cached. See StaffOnly.
  namespace :admin do
    root "dashboards#show"
    resource :moderation, only: :show
    resources :listings, only: %i[index show] do
      scope module: :listings do
        resource :hiding, only: %i[create destroy]
        resource :report_dismissal, only: :create
      end
    end
    resources :reports, only: %i[index show]
    resources :users, only: %i[index show edit update] do
      scope module: :users do
        resource :ban, only: %i[create destroy]
        resource :listing_limit, only: :update
      end
    end
    resources :admin_actions, only: %i[index show]
    mount MissionControl::Jobs::Engine, at: "/jobs"
  end

  # Installable app: manifest and service worker, outside the language scope.
  get "manifest.json" => "rails/pwa#manifest", as: :pwa_manifest
  get "service-worker.js" => "rails/pwa#service_worker", as: :pwa_service_worker

  # "/" picks a language and redirects. Every public page lives under /ne or /en,
  # so a CDN never serves one language to someone who asked for the other.
  root "locale_redirects#show"

  scope "/:locale", locale: /ne|en/ do
    get "/", to: "home#show", as: :home

    resource :verification, only: %i[new create]
    resource :session, only: %i[new create destroy]

    resource :search, only: :show
    get "terms", to: "pages#show", page: "terms", as: :terms_page
    get "privacy", to: "pages#show", page: "privacy", as: :privacy_page
    get "safety", to: "pages#show", page: "safety", as: :safety_page
    resources :favorites, only: :index

    resource :account, only: %i[show update destroy] do
      resources :listings, only: :index, module: :accounts
    end

    resources :listings, except: :index do
      scope module: :listings do
        resource :renewal, only: :create
        resource :closure, only: :create
        resource :map, only: :show
        resource :actions, only: :show
        resource :contact, only: :create
        resource :favorite, only: %i[create destroy]
        resources :reports, only: %i[new create]
      end
    end
  end
end
