require "rails_helper"

RSpec.describe Activities::Employment::AddYourWorkController, type: :controller do
  include_context "activity_hub"

  render_views

  let(:activity_flow) { create(:activity_flow) }
  let(:tracked_flow) { activity_flow }

  before do
    session[:flow_id] = activity_flow.id
    session[:flow_type] = :activity
  end

  describe "#show" do
    let(:perform_tracked_action) { get :show }

    it "renders properly" do
      get :show
      expect(response).to be_successful
    end

    it "renders the header and description" do
      get :show
      expect(response.body).to include(I18n.t("activities.employment.add_your_work.show.header"))
      expect(response.body).to include(CGI.escapeHTML(I18n.t("activities.employment.add_your_work.show.description")))
    end

    it "groups the radio choices under an associated legend" do
      get :show

      fieldset = Capybara.string(response.body).find(:fieldset, I18n.t("activities.employment.add_your_work.show.legend"))
      expect(fieldset).to have_selector("legend", text: I18n.t("activities.employment.add_your_work.show.legend"), exact_text: true, normalize_ws: true)
      expect(fieldset).to have_selector("input[type='radio'][name='add_work_method']", count: 3)
    end

    context "with a missing selection error" do
      before do
        get :show, flash: { add_work_method_error: I18n.t("shared.next_path.notice_no_answer") }
      end

      it "shows the error after the description and immediately before the radio form" do
        rendered = Capybara.string(response.body)

        expect(rendered).to have_selector("p + .usa-alert + form[action='#{activities_flow_income_add_your_work_path}']")
        expect(rendered).to have_text(I18n.t("shared.next_path.notice_no_answer"), count: 1)
      end
    end

    context "when showing months required" do
      let(:months_required_text) do
        "#{I18n.t("activities.hub.months_required_label")} #{I18n.t("activities.hub.months_required_any", count: activity_flow.required_month_count)}"
      end

      before { get :show }

      it "shows how many months can be chosen from the reporting period" do
        expect(Capybara.string(response.body)).to have_selector("p", text: months_required_text, exact_text: true, normalize_ws: true)
      end

      context "with an invitation for the last complete month" do
        let(:activity_flow) { create(:activity_flow, activity_flow_invitation: create(:activity_flow_invitation, verification_range: "last_complete_month")) }

        it "hides the months required" do
          expect(response).to have_http_status(:ok)
          expect(Capybara.string(response.body)).to have_no_text(I18n.t("activities.hub.months_required_label"))
        end
      end
    end

    it "uses work in the heading and browser title for other flows" do
      get :show

      rendered = Capybara.string(response.body)
      expect(rendered).to have_selector("h1", text: "Choose how you want to add your work")
      expect(rendered).to have_title(/Choose how you want to add your work/)
    end

    context "with a three-month reporting period" do
      let(:activity_flow) { create(:activity_flow, reporting_window_months: 3, employment_focused: true) }

      it "renders the reporting period beneath the header" do
        get :show

        rendered = Capybara.string(response.body)
        reporting_period_label = I18n.t("activities.hub.empty_state_reporting_period_label")
        expect(rendered).to have_selector(
          "h1 + p",
          text: "#{reporting_period_label} #{activity_flow.reporting_window_display}",
          normalize_ws: true
        )
      end

      it "renders the seasonal job accordion" do
        get :show

        expect(response.body).to include(I18n.t("activities.employment.add_your_work.show.seasonal_job_accordion.title"))
      end
    end

    context "with a twelve-month reporting period" do
      let(:activity_flow) { create(:activity_flow, reporting_window_months: 12, employment_focused: true) }

      it "does not render the seasonal job accordion" do
        get :show

        expect(response.body).not_to include(I18n.t("activities.employment.add_your_work.show.seasonal_job_accordion.title"))
      end
    end

    it "renders all three options with bolded labels and their hints" do
      get :show

      %w[automatic paid unpaid].each do |option|
        label = CGI.escapeHTML(I18n.t("activities.employment.add_your_work.show.options.#{option}.label"))
        expect(response.body).to include("<span class=\"text-bold\">#{label}</span>")
        expect(response.body).to include(CGI.escapeHTML(I18n.t("activities.employment.add_your_work.show.options.#{option}.hint")))
      end
    end

    it "renders the updated unpaid work description" do
      get :show

      rendered = Capybara.string(response.body)
      expect(rendered).to have_text(
        I18n.t("activities.employment.add_your_work.show.options.unpaid.hint")
      )
    end

    it "does not render the hint as an attribute on the radio input" do
      get :show
      expect(response.body).not_to include("hint=")
    end

    it "links the activity header and exit confirmation to the activity hub" do
      get :show

      rendered = Capybara.string(response.body)
      header = rendered.find("[data-controller='activity-flow-header']")
      expect(header).to have_link(I18n.t("activities.activity_header_component.exit"), href: activities_flow_root_path)
      expect(rendered).to have_link(I18n.t("activities.activity_header_component.modal.exit_link"), href: activities_flow_root_path, visible: :all)
    end

    context "with a tokenized community engagement flow" do
      let(:invitation) { create(:activity_flow_invitation) }
      let(:activity_flow) { create(:activity_flow, activity_flow_invitation: invitation, reporting_window_months: 3) }

      it "shows the standalone seasonal job accordion" do
        get :show

        rendered = Capybara.string(response.body)
        expect(rendered).to have_button(I18n.t("activities.employment.add_your_work.show.seasonal_job_accordion.title"))
        expect(rendered).to have_no_selector("h2", text: I18n.t("activities.common_questions.heading"))
      end
    end

    context "with an employment-focused flow" do
      let(:activity_flow) { create(:activity_flow, employment_focused: true) }

      it "explains paid work and reporting unpaid work later" do
        get :show

        expect(Capybara.string(response.body)).to have_text(
          I18n.t("activities.employment.add_your_work.show.employment_focused.description")
        )
      end

      it "uses job in the heading and browser title" do
        get :show

        rendered = Capybara.string(response.body)
        expect(rendered).to have_selector("h1", text: "Choose how you want to add your job")
        expect(rendered).to have_title(/Choose how you want to add your job/)
        expect(rendered).to have_no_text("Choose how you want to add your work")
      end

      it "uses the bold in-kind work label" do
        get :show

        rendered = Capybara.string(response.body)
        expect(rendered).to have_selector("label .text-bold", text: I18n.t("activities.employment.add_your_work.show.employment_focused.options.unpaid.label"), exact_text: true)
        expect(rendered).to have_text(I18n.t("activities.employment.add_your_work.show.employment_focused.options.unpaid.hint"))
        expect(rendered).to have_no_text(I18n.t("activities.employment.add_your_work.show.options.unpaid.hint"))
        expect(rendered).to have_no_text("Enter unpaid or in-kind work")
      end

      it "renders the reporting period with a bold label" do
        get :show

        rendered = Capybara.string(response.body)
        expect(rendered).to have_selector("strong", text: "Reporting period:")
        expect(rendered).to have_text(activity_flow.reporting_window_display)
      end

      it "does not render the activity flow header" do
        get :show

        expect(Capybara.string(response.body)).to have_no_selector("[data-controller='activity-flow-header']")
      end

      it "omits common questions for a generic link" do
        get :show

        rendered = Capybara.string(response.body)
        expect(rendered).to have_selector("h1", text: I18n.t("activities.employment.add_your_work.show.employment_focused.header"))
        expect(rendered).to have_no_selector("h2", text: I18n.t("activities.common_questions.heading"))
      end
    end

    context "with a tokenized employment-focused flow" do
      let(:invitation) { create(:activity_flow_invitation, employment_focused: true) }
      let(:activity_flow) do
        create(:activity_flow, activity_flow_invitation: invitation, employment_focused: true, reporting_window_months: reporting_window_months)
      end
      let(:reporting_window_months) { 3 }
      let(:rendered) { Capybara.string(response.body) }
      let(:questions_key) { "activities.employment.add_your_work.show.employment_focused.common_questions" }
      let(:seasonal_job_title) { I18n.t("activities.employment.add_your_work.show.seasonal_job_accordion.title") }
      let(:agency_name) { I18n.t("shared.agency_full_name.sandbox") }

      before { get :show }

      it "wires all three collapsed questions to help-text tracking" do
        tracking_button = 'button[aria-expanded="false"][data-controller="common-questions"][data-action="click->common-questions#view"][data-page="employment_add_your_work"]'

        expect(rendered).to have_selector("h2", text: I18n.t("activities.common_questions.heading"))
        expect(rendered).to have_selector("#{tracking_button}[data-section-identifier='unpaid_work']", text: I18n.t("#{questions_key}.unpaid_work.title"))
        expect(rendered).to have_selector("#{tracking_button}[data-section-identifier='seasonal_job']", text: seasonal_job_title)
        expect(rendered).to have_selector("#{tracking_button}[data-section-identifier='connect_payroll_account']", text: I18n.t("#{questions_key}.connect_payroll_account.title"))
      end

      it "renders the agency-specific answers and payroll intro" do
        expect(rendered).to have_text(I18n.t("#{questions_key}.unpaid_work.body", agency_name: agency_name))
        expect(rendered).to have_text(I18n.t("#{questions_key}.seasonal_job.body", agency_name: agency_name))
        expect(rendered).to have_text(I18n.t("#{questions_key}.connect_payroll_account.intro"))
      end

      context "with a twelve-month reporting period" do
        let(:reporting_window_months) { 12 }

        it "shows the unpaid work and payroll questions without seasonal guidance" do
          expect(rendered).to have_button(I18n.t("#{questions_key}.unpaid_work.title"))
          expect(rendered).to have_button(I18n.t("#{questions_key}.connect_payroll_account.title"))
          expect(rendered).to have_no_button(seasonal_job_title)
        end
      end
    end

    it_behaves_like "tracks an event", TrackEvent::EmploymentAddYourWorkViewed
  end

  describe "#create" do
    it "redirects to employer search when connecting work automatically" do
      post :create, params: { add_work_method: "connect_automatically" }
      expect(response).to redirect_to(activities_flow_income_employer_search_path)
    end

    it "redirects to self-attested employment when entering paid work manually" do
      post :create, params: { add_work_method: "enter_paid_manually" }
      expect(response).to redirect_to(new_activities_flow_income_employment_path(compensation_type: "paid"))
    end

    it "redirects to self-attested employment when entering unpaid work manually" do
      post :create, params: { add_work_method: "enter_unpaid_manually" }
      expect(response).to redirect_to(new_activities_flow_income_employment_path(compensation_type: "unpaid_or_in_kind"))
    end

    it "redirects back with an alert when nothing is selected" do
      post :create
      expect(flash[:add_work_method_error]).to eq(I18n.t("shared.next_path.notice_no_answer"))
      expect(response).to redirect_to(activities_flow_income_add_your_work_path)
    end

    context "with an employment-focused flow" do
      let(:activity_flow) { create(:activity_flow, employment_focused: true) }

      it "preserves the in-kind compensation type for manual entry" do
        post :create, params: { add_work_method: "enter_unpaid_manually" }

        expect(response).to redirect_to(new_activities_flow_income_employment_path(compensation_type: "unpaid_or_in_kind"))
      end

      it "preserves the paid compensation type for manual entry" do
        post :create, params: { add_work_method: "enter_paid_manually" }

        expect(response).to redirect_to(new_activities_flow_income_employment_path(compensation_type: "paid"))
      end
    end

    it "redirects back with an alert when the selection is not recognized" do
      post :create, params: { add_work_method: "something_else" }
      expect(flash[:add_work_method_error]).to eq(I18n.t("shared.next_path.notice_no_answer"))
      expect(response).to redirect_to(activities_flow_income_add_your_work_path)
    end

    it "does not track a submitted event when nothing is selected" do
      expect(EventTrackingJob).not_to receive(:perform_later)
        .with(TrackEvent::EmploymentAddYourWorkSubmitted, anything, anything)

      post :create
    end

    %w[connect_automatically enter_paid_manually enter_unpaid_manually].each do |add_work_method|
      context "when the applicant selects #{add_work_method}" do
        let(:perform_tracked_action) { post :create, params: { add_work_method: add_work_method } }

        it_behaves_like "tracks an event", TrackEvent::EmploymentAddYourWorkSubmitted,
          extra_attributes: -> { { add_work_method: add_work_method } }
      end
    end
  end

  describe "#add_jobs" do
    it "renders properly" do
      get :add_jobs
      expect(response).to be_successful
    end

    it "renders the header and reporting period" do
      get :add_jobs
      expect(response.body).to include(I18n.t("activities.employment.add_your_work.add_jobs.header"))
      expect(response.body).to include(activity_flow.reporting_window_display)
    end

    it "does not render a jobs summary box when no jobs have been added" do
      get :add_jobs
      expect(response.body).not_to include(I18n.t("activities.employment.add_your_work.add_jobs.jobs_added_heading", count: 0))
    end

    context "with a manually entered job" do
      before { create(:employment_activity, activity_flow: activity_flow, employer_name: "Acme Co") }

      it "lists the manually entered job" do
        get :add_jobs
        expect(response.body).to include(
          CGI.escapeHTML(I18n.t("activities.employment.add_your_work.add_jobs.job_manual", name: "Acme Co"))
        )
      end
    end

    context "with a payroll-connected job" do
      before do
        payroll_account = create(:payroll_account, :pinwheel_fully_synced, flow: activity_flow)
        create(:activity_flow_employment_summary,
          activity_flow: activity_flow,
          payroll_account: payroll_account,
          employer_name: "Connected Co"
        )
      end

      it "lists the connected job" do
        get :add_jobs
        expect(response.body).to include(
          CGI.escapeHTML(I18n.t("activities.employment.add_your_work.add_jobs.job_connected", name: "Connected Co"))
        )
      end
    end
  end

  describe "#create_add_jobs" do
    context "after linking Argyle employment" do
      before { create(:payroll_account, :argyle_fully_synced, flow: activity_flow) }

      it "tracks continuing with additional jobs" do
        expect(EventTrackingJob).to receive(:perform_later).with(TrackEvent::ApplicantContinuedFromAddJobsPage, anything,
          hash_including(activity_flow_id: activity_flow.id, has_additional_jobs: true))

        post :create_add_jobs, params: { additional_jobs: "true" }
      end

      it "tracks continuing without additional jobs" do
        expect(EventTrackingJob).to receive(:perform_later).with(TrackEvent::ApplicantContinuedFromAddJobsPage, anything,
          hash_including(activity_flow_id: activity_flow.id, has_additional_jobs: false))

        post :create_add_jobs, params: { additional_jobs: "false" }
      end

      it "does not track an invalid answer" do
        expect(EventTrackingJob).not_to receive(:perform_later).with(TrackEvent::ApplicantContinuedFromAddJobsPage, anything, anything)

        post :create_add_jobs
      end
    end

    it "does not add payroll events to a self-attested flow" do
      create(:employment_activity, activity_flow: activity_flow)
      expect(EventTrackingJob).not_to receive(:perform_later).with(TrackEvent::ApplicantContinuedFromAddJobsPage, anything, anything)

      post :create_add_jobs, params: { additional_jobs: "false" }
    end

    it "does not add Argyle decision tracking to Pinwheel-only flows" do
      create(:payroll_account, :pinwheel_fully_synced, flow: activity_flow)
      expect(EventTrackingJob).not_to receive(:perform_later).with(TrackEvent::ApplicantContinuedFromAddJobsPage, anything, anything)

      post :create_add_jobs, params: { additional_jobs: "true" }
    end

    it "redirects back to add_your_work when answering yes" do
      post :create_add_jobs, params: { additional_jobs: "true" }
      expect(response).to redirect_to(activities_flow_income_add_your_work_path)
    end

    it "redirects to after_activity_path when answering no" do
      post :create_add_jobs, params: { additional_jobs: "false" }
      expect(response).to redirect_to(activities_flow_root_path)
    end

    it "redirects back with an alert when nothing is selected" do
      post :create_add_jobs
      expect(flash[:slim_alert][:message]).to eq(I18n.t("shared.next_path.notice_no_answer"))
      expect(response).to redirect_to(activities_flow_income_add_jobs_path)
    end

    it "redirects back with an alert when the value is not recognized" do
      post :create_add_jobs, params: { additional_jobs: "maybe" }
      expect(flash[:slim_alert][:message]).to eq(I18n.t("shared.next_path.notice_no_answer"))
      expect(response).to redirect_to(activities_flow_income_add_jobs_path)
    end
  end
end
