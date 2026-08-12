Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  root "dashboards#show"

  resources :prescriptions, only: %i[index show new create destroy] do
    post :restart, on: :member
  end
  resources :patients, only: %i[show update]
  resources :reminder_schedules, only: :update
  resources :reminder_occurrences, only: :update do
    post :dispatch_due, on: :collection
  end
  resources :push_subscriptions, only: %i[create destroy]
  resource :settings, only: %i[show update] do
    post :test_notification, on: :member
  end

  namespace :android do
    resources :alarms, only: :index do
      member do
        post :take
        post :skip
        post :snooze
        post :fired
      end
    end
  end
end
