Rails.application.routes.draw do
  devise_for :users

  scope "(:locale)", locale: /#{I18n.available_locales.join("|")}/, format: "html" do
    # Your application routes go here
    root "pages#home"

    get "/health", to: "health_check#ok"
    get "/health/test_queueing", to: "health_check#test_queueing"
    get "/health/test_rendering", to: "health_check#test_rendering"
    get "/help", to: "help#index", as: :help
    get "/help/:topic", to: "help#show", as: :help_topic
    get "/activities/help", to: "activities/help#index", as: :activities_flow_help
    get "/activities/help/:topic", to: "activities/help#show", as: :activities_flow_help_topic
    get "/maintenance", to: "maintenance#show"
    get "/technical_difficulties", to: "maintenance#technical_difficulties"
    # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

    # Feedback CTA
    get "/feedback", to: "feedbacks#show", as: :feedbacks

    # RFI (mail) origin tracking route for LA
    get "/start", to: "pages#home", defaults: { origin: "mail" }

    # Tokenized links
    get "/start/:token", to: "cbv/entries#show", as: :start_flow, token: /[^\/]+/

    scope "/cbv", as: :cbv_flow, module: :cbv do
      resource :entry, only: %i[show create]
      resource :employer_search, only: %i[show]
      resource :synchronizations, only: %i[show update]
      resource :synchronization_failures, only: %i[show]
      resource :summary, only: %i[show update]
      resource :submit, only: %i[show update], format: %i[html pdf]
      resource :missing_results, only: %i[show]
      resource :success, only: %i[show]
      resource :add_job, only: %i[show create]
      resource :other_job, only: %i[show update]
      resource :payment_details, only: %i[show update]
      resource :expired_invitation, only: %i[show]
      resource :applicant_information, only: %i[show update]

      # Generic link
      scope "links/:client_agency_id", constraints: { client_agency_id: Regexp.union(Rails.application.config.client_agencies.client_agency_ids) } do
        root to: "generic_links#show", as: :new
      end

      # Session management
      post "session/refresh", to: "sessions#refresh", as: :session_refresh
      get "session/end", to: "sessions#end", as: :session_end
      get "session/timeout", to: "sessions#timeout", as: :session_timeout
    end

    scope "/activities", as: :activities_flow, module: :activities do
      root to: "activities#index"
      resource :expired_invitation, only: %i[show]
      resource :stale_tab, only: %i[show]
      resource :entry, only: %i[show], controller: "entries"
      post "presigned_uploads", to: "presigned_uploads#create", as: :presigned_uploads
      if ENV["UNSCANNED_BUCKET_NAME"].blank?
        post "local_uploads", to: "local_uploads#create", as: :local_uploads
      end
      resources :community_service, only: %i[new create edit update destroy], controller: "volunteering" do
        resources :document_uploads, only: %i[new create destroy], controller: "/activities/document_uploads"
        resource :month_selection, only: %i[edit update], controller: "/activities/month_selections"
        resources :months, only: %i[edit update], controller: "volunteering/months"

        member do
          get :review
          patch :save_review
        end
      end
      concern :work_program_routes do |options|
        resources :work_programs, path: options[:path], only: %i[new create edit update destroy] do
          resources :document_uploads, only: %i[new create destroy], controller: "/activities/document_uploads"
          resource :month_selection, only: %i[edit update], controller: "/activities/month_selections"
          resources :months, only: %i[edit update], controller: "work_programs/months"

          member do
            get :review
            patch :save_review
          end
        end
      end
      concerns :work_program_routes, path: "work_programs"
      # Accept bookmarked URLs and forms opened before the activity was renamed.
      scope as: :legacy, defaults: { work_program_form_key: "job_training_activity" } do
        concerns :work_program_routes, path: "job_training"
      end
      resource :summary, only: %i[show update], controller: "summary"
      resource :submit, only: %i[show], controller: "submit", format: %i[html pdf]
      resource :success, only: %i[show], controller: "success"
      scope "/income", as: :income do
        resource :add_your_work, only: %i[show create], controller: "employment/add_your_work"
        get "add_your_work/add_jobs", to: "employment/add_your_work#add_jobs", as: :add_jobs
        post "add_your_work/add_jobs", to: "employment/add_your_work#create_add_jobs"
        resource :employer_search, only: %i[show], controller: "income/employer_searches"
        resource :payroll_consent, only: %i[show create], controller: "income/payroll_consents"
        resource :synchronizations, only: %i[show update], controller: "income/synchronizations"
        resource :synchronization_failures, only: %i[show], controller: "income/synchronization_failures"
        resource :employment_selection, only: %i[show update], controller: "income/employment_selections"
        resource :payment_details, only: %i[show update], controller: "income/payment_details"
        resources :employment, only: %i[new create edit update], controller: "/activities/employment" do
          resources :document_uploads, only: %i[new create destroy], controller: "/activities/document_uploads"
          resource :month_selection, only: %i[edit update], controller: "employment/month_selections"
          resources :months, only: %i[edit update], controller: "employment/months"
          member do
            get :review
            patch :save_review
          end
        end
      end

      scope "/education", as: :education do
        resource :add_your_education, only: %i[show create], controller: "education/add_your_education"
        resource :other, only: %i[show], controller: "education/other"
      end

      get "/education/error", to: "education#error", as: :education_error
      resources :education, only: %i[new create show update edit destroy], controller: "education" do
        collection do
          get :verify
        end
        patch "sync", to: "education#sync", as: :sync
        resources :document_uploads, only: %i[new create destroy], controller: "/activities/document_uploads"
        resource :add_your_term, only: %i[edit update], controller: "education/add_your_term"
        resources :term_credit_hours, only: %i[edit update], controller: "education/term_credit_hours"

        member do
          get :review
          patch :save_review
        end
      end

      # Tokenized links
      get "start/:token/override", to: "overrides#show", as: :override
      post "start/:token/override", to: "overrides#create"
      get "start/:token", to: "entries#show", as: :start, token: /[^\/]+/

      # Generic links by agency
      scope "links/:client_agency_id", constraints: { client_agency_id: Regexp.union(Rails.application.config.client_agencies.client_agency_ids) } do
        root to: "entries#show", as: :new
      end
    end

    get "/households/start/:token", to: "households#show", as: :household_start, token: /[^\/]+/
    post "/households/start/:token/members/:member_id", to: "household_members#create", as: :household_member_launch, token: /[^\/]+/
  end

  namespace :webhooks do
    namespace :pinwheel do
      resources :events, only: :create
    end

    namespace :argyle do
      resources :events, only: :create
    end
  end

  namespace :api do
    get "document_scan_statuses/:signed_id", to: "document_scan_statuses#show", as: :document_scan_status
    scope :v1 do
      post "/invitations", to: "invitations#create"
      delete "/invitations/:token", to: "invitations#expire"
      delete "/:flow_type/invitations/:token", to: "invitations#expire"
    end

    scope :v2, module: :v2 do
      post "/:invitation_type/invitations",
        to: "invitations#create",
        constraints: { invitation_type: /community-engagement|employment/ }
    end

    scope :pinwheel do
      post "/tokens" => "pinwheel#create_token"
    end

    scope :argyle do
      post "/tokens" => "argyle#create"
    end

    scope :events do
      post :user_action, to: "user_events#user_action"
    end
  end

  mount MissionControl::Jobs::Engine, at: "/jobs"

  match "/404", to: "pages#error_404", via: :all
  match "/500", to: "pages#error_500", via: :all

  if Rails.application.config.is_internal_environment
    mount Lookbook::Engine, at: "/lookbook"
    get  "/launcher",          to: "launcher#launcher"
    post "/launcher",          to: "launcher#simple_create"
    get  "/launcher/advanced", to: "launcher#advanced"
    post "/launcher/advanced", to: "launcher#create"
    get  "/demo",              to: redirect("/launcher")
  end
end
