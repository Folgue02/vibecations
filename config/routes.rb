Rails.application.routes.draw do
  devise_for :users

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Everything waiting for an answer. Was /notifications behind three tabs.
  get "inbox" => "inbox#show", as: :inbox
  get "notifications", to: redirect("/inbox")

  # Push. The service worker must be served from the site root, or its scope
  # cannot cover the whole app — a worker at /assets/… can only receive push for
  # /assets/…, which is nothing.
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # One row per browser; the endpoint is its address, so that identifies it.
  # No id in the URL: the endpoint the browser gave us *is* the address of the
  # device, and it is what the browser has to hand when unsubscribing.
  post "push_subscriptions" => "push_subscriptions#create", as: :push_subscriptions
  delete "push_subscriptions" => "push_subscriptions#destroy"
  # Sends one to yourself, so "is it me, the browser, or the server?" is one tap
  # rather than an afternoon.
  # NOT `as: :test_push_subscription` — that helper is named test_*, and Minitest
  # collects every test_* method on a TestCase as a test case of its own.
  post "push_subscriptions/test" => "push_subscriptions#test", as: :push_subscription_test

  # Location autocomplete proxy (hides the provider key; signed-in only).
  get "geocode" => "geocode#index", as: :geocode
  # What is at this point — offers a name for a dropped pin, never fills one in.
  get "geocode/at" => "geocode#show", as: :geocode_at

  # Public profiles, addressed by friend code (see User#to_param).
  resources :users, only: :show, param: :friend_code

  resource :settings, only: [ :show, :update ]
  get "settings/profile", to: "settings#profile", as: :profile_settings
  patch "settings/profile", to: "settings#update_profile"
  get "settings/account", to: "settings#account", as: :account_settings
  patch "settings/account", to: "settings#update_account"
  get "settings/notifications", to: "settings#notifications", as: :notifications_settings
  patch "settings/notifications", to: "settings#update_notifications"
  # Trip tips ("What you can do" on trip Home) are a preference of the person,
  # not of a trip — so the toggle lives here, and Home's dismiss button posts to
  # the same place. See SettingsController#update_tips.
  patch "settings/tips", to: "settings#update_tips", as: :tips_settings

  # Chats and Friends are separate screens: "who am I talking to" and "who do I
  # know" turned out to be different questions, and one merged list answered
  # both badly. They cross at the top bar, and at a friend row's Message action.
  get "chats" => "chats#index", as: :chats
  get "chats/new" => "chats#new", as: :new_chat
  get "friends" => "friends#index", as: :friends
  # Old addresses stay working — bookmarks, and the merged page that briefly
  # replaced both.
  get "people", to: redirect("/chats")
  get "friendships", to: redirect("/friends")
  get "conversations", to: redirect("/chats")

  resources :friendships, only: [ :new, :create, :destroy ] do
    member do
      patch :accept
      patch :reject
    end
  end

  resources :vacations do
    member do
      patch :start
      patch :finish
      patch :revert_to_planning
      patch :reopen
      patch :begin_planning # preplan -> planning
    end
    # Preplan proposals: candidate date ranges and trip visions the group votes on.
    resources :date_proposals, only: [ :create, :update, :destroy ], shallow: true do
      member do
        post :vote
        patch :lock_in
      end
    end
    resources :visions, only: [ :create, :update, :destroy ], shallow: true do
      member do
        post :vote
        patch :lock_in
      end
    end
    resources :events, only: [ :show, :new, :create, :edit, :update, :destroy ], shallow: true do
      member do
        post :react, to: "reactions#toggle", defaults: { reactable_type: "Event" }
        patch :approve
      end
    end
    resources :stays, only: [ :show, :new, :create, :edit, :update, :destroy ], shallow: true do
      member do
        post :react, to: "reactions#toggle", defaults: { reactable_type: "Stay" }
        patch :approve
      end
    end
    # The budget target and your pledge are both edited in an overlay over the
    # Finances panel (see TripPage#render_overlay).
    # Directions to a point, as an overlay: three apps named on three buttons,
    # which a popup is too small to hold and a dropdown inside a Leaflet bubble
    # was pretending to be.
    get "directions" => "directions#show", as: :directions
    resource :budget, only: [ :edit, :update ]
    # The trip's own cost lines — money with nothing on the itinerary to hang
    # off. Shallow, because a line is a record of its own once it exists.
    resources :general_costs, only: [ :new, :create, :edit, :update, :destroy ], shallow: true
    resource :settings, only: [ :edit, :update ], controller: "vacation_settings"
    # `show` is the boarding pass in an overlay — what a travel pin on the map
    # opens, so tapping one doesn't throw you out to the Travel tab.
    resources :travel_plans, only: [ :show, :new, :create, :update, :destroy ], shallow: true
    resources :pledges, only: [ :new, :create, :update, :destroy ], shallow: true
    resources :memberships, only: [ :create, :update, :destroy ], shallow: true do
      member do
        patch :accept
        patch :reject
      end
    end
    resources :conversations, only: [ :create ] # thread creation (vacation-scoped)
  end

  # Conversations (vacation channels and direct messages) and their messages live
  # at the top level; a channel reaches its vacation via conversation.vacation.
  # No :index — /conversations redirects to People (above).
  resources :conversations, only: [ :show ] do
    resources :messages, only: [ :index, :create ]
    post :direct, on: :collection # open/start a DM with params[:with_user_id]
    post :read, on: :member       # advance the read pointer as messages arrive live
  end

  # Signed-in users land on their vacations; everyone else on the marketing page.
  authenticated :user do
    root "vacations#index", as: :authenticated_root
  end
  root "pages#home"
end
