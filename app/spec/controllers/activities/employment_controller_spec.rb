require "rails_helper"

RSpec.describe Activities::EmploymentController, type: :controller do
  include_context "activity_hub"

  render_views

  let(:activity_flow) { create(:activity_flow, volunteering_activities_count: 0, work_program_activities_count: 0, education_activities_count: 0, reporting_window_months: 1) }

  before do
    session[:flow_id] = activity_flow.id
    session[:flow_type] = :activity
  end

  describe "GET #new" do
    let(:tracked_flow) { activity_flow }
    let(:perform_tracked_action) { get :new }

    context "for an employment_focused activity" do
      before { activity_flow.update!(employment_focused: true) }

      it "bolds the paid field labels and preserves the employer name requirement" do
        get :new, params: { compensation_type: "paid" }

        rendered = Capybara.string(response.body)
        expect(rendered).to have_selector("input[name='employment_activity[employer_name]'][required]")
        expect(rendered).to have_selector(
          "label[for='employment_activity_employer_name']",
          text: "#{I18n.t('activities.employment_info.employer_name')}*",
          exact_text: true
        )
        %w[employer_name street_address street_address_line_2 city state zip_code contact_name contact_email contact_phone_number].each do |field|
          expect(rendered).to have_selector("label[for='employment_activity_#{field}'] strong")
        end
      end

      it "omits unpaid-work help when entering in-kind employment" do
        get :new, params: { compensation_type: "unpaid_or_in_kind" }

        rendered = Capybara.string(response.body)
        expect(rendered).to have_text(I18n.t("activities.employment_info.title"))
        expect(rendered).to have_no_button(I18n.t("activities.employment_info.unpaid_or_in_kind.accordion.title"))
      end

      it "bolds the unpaid_or_in_kind field labels and preserves the employer name requirement" do
        get :new, params: { compensation_type: "unpaid_or_in_kind" }

        rendered = Capybara.string(response.body)
        expect(rendered).to have_selector("input[name='employment_activity[employer_name]'][required]")
        %w[employer_name street_address street_address_line_2 city state zip_code contact_name contact_email contact_phone_number].each do |field|
          expect(rendered).to have_selector("label[for='employment_activity_#{field}'] strong")
        end
      end
    end

    context "for a standard CE activity" do
      before { activity_flow.update!(employment_focused: false) }

      it "bolds the paid field labels and preserves the employer name requirement" do
        get :new, params: { compensation_type: "paid" }

        rendered = Capybara.string(response.body)
        expect(rendered).to have_selector("input[name='employment_activity[employer_name]'][required]")
        %w[employer_name street_address street_address_line_2 city state zip_code contact_name contact_email contact_phone_number].each do |field|
          expect(rendered).to have_selector("label[for='employment_activity_#{field}'] strong")
        end
      end

      it "bolds the unpaid_or_in_kind field labels and preserves the employer name requirement" do
        get :new, params: { compensation_type: "unpaid_or_in_kind" }

        rendered = Capybara.string(response.body)
        expect(rendered).to have_selector("input[name='employment_activity[employer_name]'][required]")
        %w[employer_name street_address street_address_line_2 city state zip_code contact_name contact_email contact_phone_number].each do |field|
          expect(rendered).to have_selector("label[for='employment_activity_#{field}'] strong")
        end
      end
    end


    it_behaves_like "an activity header controlled by employment focus", :activity_flow, -> { get :new }

    it_behaves_like "tracks an event", TrackEvent::EmploymentInfoViewed, extra_attributes: -> { { employment_activity_id: nil } }

    it "renders the form with the page title" do
      get :new

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("activities.employment_info.title"))
    end

    it "renders the employer name field" do
      get :new

      expect(response.body).to include(I18n.t("activities.employment_info.employer_name"))
    end

    it "omits the unpaid work accordion for paid work" do
      get :new, params: { compensation_type: "paid" }

      expect(Capybara.string(response.body)).to have_no_selector("#unpaid-or-in-kind-work-button")
    end

    it "associates the self-employed instructions with their fields" do
      get :new

      rendered = Capybara.string(response.body)
      expect(rendered).to have_selector("#employment_activity_employer_name[aria-describedby='employer_name_hint']")
      expect(rendered).to have_selector("#employer_name_hint.usa-hint", text: I18n.t("activities.employment_info.employer_name_hint"))
      expect(rendered).to have_selector("#employment_activity_street_address[aria-describedby='street_address_hint']")
      expect(rendered).to have_selector("#street_address_hint.usa-hint", text: I18n.t("activities.employment_info.street_address_hint"))
    end

    it "renders the combobox for state selection" do
      get :new

      expect(response.body).to include("usa-combo-box")
    end

    it "renders the phone input with icon" do
      get :new

      expect(response.body).to include("usa-input-group")
    end

    context "when entering unpaid or in-kind work" do
      before do
        get :new, params: { compensation_type: "unpaid_or_in_kind" }
      end

      it "renders the unpaid or in-kind work content" do
        rendered = Capybara.string(response.body)

        expect(rendered).to have_selector("h1", text: I18n.t("activities.employment_info.unpaid_or_in_kind.title"))
        expect(rendered).to have_no_text(I18n.t("activities.employment_info.unpaid_or_in_kind.unpaid.description"))
        I18n.t("activities.employment_info.unpaid_or_in_kind.description").split("\n\n").each do |paragraph|
          expect(rendered).to have_text(paragraph)
        end
        expect(rendered).to have_text(I18n.t("activities.employment_info.unpaid_or_in_kind.contact_information_description"))
      end

      it "renders a collapsed accordion that tracks help-text views" do
        rendered = Capybara.string(response.body)
        accordion = rendered.find("#unpaid-or-in-kind-work-button")

        expect(accordion["aria-expanded"]).to eq("false")
        expect(accordion["data-action"]).to eq("click->common-questions#view")
        expect(accordion["data-section-identifier"]).to eq("unpaid_or_in_kind_work")
        expect(accordion["data-page"]).to eq("employment_information")
        expect(rendered).to have_selector("#unpaid-or-in-kind-work-content ul > li", count: 4)
        expect(rendered).to have_text(I18n.t("activities.employment_info.unpaid_or_in_kind.accordion.item_1"))
        expect(rendered).to have_text(I18n.t("activities.employment_info.unpaid_or_in_kind.accordion.item_2"))
        expect(rendered).to have_text(I18n.t("activities.employment_info.unpaid_or_in_kind.accordion.item_3"))
        expect(rendered).to have_text(I18n.t("activities.employment_info.unpaid_or_in_kind.accordion.item_4"))
      end

      it "uses work-focused labels and helper text without the self-employed checkbox" do
        rendered = Capybara.string(response.body)

        expect(rendered).to have_text(I18n.t("activities.employment_info.unpaid_or_in_kind.employer_name"))
        expect(rendered).to have_selector(
          "#employer_name_hint.usa-hint",
          text: I18n.t("activities.employment_info.employer_name_hint")
        )
        expect(rendered).to have_text(I18n.t("activities.employment_info.unpaid_or_in_kind.contact_name"))
        expect(rendered).to have_text(I18n.t("activities.employment_info.unpaid_or_in_kind.contact_email"))
        expect(rendered).to have_text(I18n.t("activities.employment_info.unpaid_or_in_kind.contact_phone_number"))
        expect(rendered).to have_no_text(I18n.t("activities.employment_info.self_employed"))
      end
    end

    context "when back_url is education_other" do
      before { get :new, params: { compensation_type: "unpaid_or_in_kind", back_url: "education_other" } }

      it "sets back_url to the education other path" do
        expect(controller.view_assigns["back_url"]).to eq(activities_flow_education_other_path)
      end
    end

    context "when back_to is absent" do
      before { get :new, params: { compensation_type: "unpaid_or_in_kind" } }

      it "sets back_url to the default add your work path" do
        expect(controller.view_assigns["back_url"]).to eq(activities_flow_income_add_your_work_path)
      end
    end

    context "when back_to is an unrecognized value" do
      before { get :new, params: { compensation_type: "unpaid_or_in_kind", back_to: "https://evil.com" } }

      it "falls back to the default add your work path, ignoring the untrusted value" do
        expect(controller.view_assigns["back_url"]).to eq(activities_flow_income_add_your_work_path)
      end
    end
  end

  context "with unpaid-only employment" do
    let(:employment_activity) { create(:employment_activity, activity_flow: activity_flow, compensation_type: :unpaid_or_in_kind) }

    before { activity_flow.update!(unpaid_work_only: true) }

    it "shows the unpaid form even when the URL requests paid employment" do
      get :new, params: { compensation_type: "paid" }

      rendered = Capybara.string(response.body)
      expect(rendered).to have_selector("h1", text: I18n.t("activities.employment_info.unpaid_or_in_kind.unpaid.title"))
      expect(rendered).to have_text(I18n.t("activities.employment_info.unpaid_or_in_kind.unpaid.description"))
      expect(rendered).to have_no_text(I18n.t("activities.employment_info.unpaid_or_in_kind.description").split("\n\n").last)
    end

    it "uses unpaid-only copy when editing unpaid work" do
      get :edit, params: { id: employment_activity.id }

      rendered = Capybara.string(response.body)
      expect(rendered).to have_selector("h1", text: I18n.t("activities.employment_info.unpaid_or_in_kind.unpaid.title"))
      expect(rendered).to have_text(I18n.t("activities.employment_info.unpaid_or_in_kind.unpaid.description"))
    end

    it "returns to the hub when going back from a validation error" do
      post :create, params: { employment_activity: { employer_name: "" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(Capybara.string(response.body)).to have_link("Back", href: activities_flow_root_path)
    end

    it "creates unpaid work when the compensation type is omitted" do
      post :create, params: { employment_activity: { employer_name: "Example work" } }

      expect(activity_flow.employment_activities.last).to be_unpaid_or_in_kind
    end

    it "does not allow submitted compensation types to bypass the restriction" do
      post :create, params: {
        compensation_type: "paid",
        employment_activity: { employer_name: "Example work", compensation_type: "paid" }
      }

      expect(activity_flow.employment_activities.last).to be_unpaid_or_in_kind
    end
  end

  describe "GET #edit" do
    let(:perform_tracked_action) { get :edit, params: { id: employment_activity.id } }
    let(:tracked_flow) { activity_flow }
    let(:employment_activity) { create(:employment_activity, activity_flow: activity_flow) }

    context "when editing standard CE unpaid or in-kind work" do
      let(:employment_activity) { create(:employment_activity, activity_flow: activity_flow, compensation_type: :unpaid_or_in_kind) }

      before { get :edit, params: { id: employment_activity.id } }

      it "retains the original title and paragraphs" do
        rendered = Capybara.string(response.body)

        expect(rendered).to have_selector("h1", text: I18n.t("activities.employment_info.unpaid_or_in_kind.title"))
        expect(rendered).to have_text(I18n.t("activities.employment_info.unpaid_or_in_kind.description").split("\n\n").first)
        expect(rendered).to have_text(I18n.t("activities.employment_info.unpaid_or_in_kind.description").split("\n\n").last)
        expect(rendered).to have_no_text(I18n.t("activities.employment_info.unpaid_or_in_kind.unpaid.description"))
      end
    end

    it_behaves_like "an activity header controlled by employment focus", :activity_flow, -> { get :edit, params: { id: employment_activity.id } }

    it_behaves_like "tracks an event", TrackEvent::EmploymentInfoViewed,
      extra_attributes: -> { { employment_activity_id: kind_of(Integer) } }

    context "when from_edit and from_review are present" do
      let(:perform_tracked_action) { get :edit, params: { id: employment_activity.id, from_edit: 1, from_review: 1 } }

      it_behaves_like "tracks an event", TrackEvent::EmploymentInfoViewed,
        extra_attributes: -> { { employment_activity_id: kind_of(Integer), from_edit: "1", from_review: "1" } }
    end

    it "renders the employment info form" do
      get :edit, params: { id: employment_activity.id }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("activities.employment_info.edit_title"))
      expect(response.body).to include(I18n.t("activities.employment_info.employer_name"))
    end
  end

  describe "POST #create" do
    let(:employment_attributes) { attributes_for(:employment_activity).except(:activity_flow) }
    let(:employment_params) { { employment_activity: employment_attributes } }
    let(:tracked_flow) { activity_flow }
    let(:perform_tracked_action) { post :create, params: employment_params }

    it_behaves_like "tracks an event", TrackEvent::EmploymentInfoSubmitted,
      extra_attributes: -> { { employment_activity_id: kind_of(Integer) } }

    context "when validation fails" do
      let(:perform_tracked_action) { post :create, params: { employment_activity: { employer_name: "" } } }

      before do
        allow_any_instance_of(EmploymentActivity).to receive(:save).and_wrap_original do |original_method, *args, &block|
          instance = original_method.receiver
          instance.errors.add(:employer_name, :blank)
          false
        end
      end

      it_behaves_like "tracks an event", TrackEvent::EmploymentInfoValidationFailed,
        extra_attributes: -> { { employment_activity_id: nil, error_fields: [ "employer_name" ] } }
    end

    it "creates an employment activity and redirects a generic flow to the first month page" do
      expect do
        post :create, params: employment_params
      end.to change(activity_flow.employment_activities, :count).by(1)

      activity = activity_flow.employment_activities.last
      expect(response).to redirect_to(edit_activities_flow_income_employment_month_path(employment_id: activity, id: 0))
    end

    context "with a tokenized flow" do
      let(:activity_flow) do
        create(
          :activity_flow,
          activity_flow_invitation: create(:activity_flow_invitation),
          volunteering_activities_count: 0,
          work_program_activities_count: 0,
          education_activities_count: 0,
          reporting_window_months: 2
        )
      end

      it "redirects to month selection" do
        post :create, params: employment_params

        activity = activity_flow.employment_activities.last
        expect(response).to redirect_to(
          edit_activities_flow_income_employment_month_selection_path(employment_id: activity)
        )
      end
    end

    context "with a one-month tokenized application" do
      let(:activity_flow) do
        create(
          :activity_flow,
          activity_flow_invitation: create(:activity_flow_invitation),
          volunteering_activities_count: 0,
          work_program_activities_count: 0,
          education_activities_count: 0,
          reporting_window_type: "application",
          reporting_window_months: 1
        )
      end

      it "redirects directly to the first month page" do
        post :create, params: employment_params

        activity = activity_flow.employment_activities.last
        expect(response).to redirect_to(
          edit_activities_flow_income_employment_month_path(employment_id: activity, id: 0)
        )
      end
    end

    it "stores submitted fields on the activity" do
      post :create, params: employment_params

      activity = activity_flow.employment_activities.last
      expect(activity).to have_attributes(employment_attributes)
    end

    it "stores the self-employed flag and clears contact fields" do
      post :create, params: employment_params.deep_merge(
        employment_activity: { is_self_employed: true, contact_name: "N/A", contact_email: "N/A", contact_phone_number: "N/A" }
      )

      activity = activity_flow.employment_activities.last
      expect(activity.is_self_employed).to be true
      expect(activity.contact_name).to be_nil
      expect(activity.contact_email).to be_nil
      expect(activity.contact_phone_number).to be_nil
    end

    it "sets data_source to self_attested by default" do
      post :create, params: employment_params

      activity = activity_flow.employment_activities.last
      expect(activity.data_source).to eq("self_attested")
    end

    it "creates the activity as a draft" do
      post :create, params: employment_params

      activity = activity_flow.employment_activities.last
      expect(activity.draft).to be(true)
    end

    it "stores unpaid or in-kind work as unpaid or in-kind" do
      post :create, params: employment_params.merge(compensation_type: "unpaid_or_in_kind")

      expect(activity_flow.employment_activities.last).to be_unpaid_or_in_kind
    end
  end

  describe "PATCH #update" do
    let(:employment_activity) { create(:employment_activity, activity_flow: activity_flow) }
    let(:tracked_flow) { activity_flow }
    let(:perform_tracked_action) do
      patch :update, params: { id: employment_activity.id, employment_activity: { employer_name: "Updated Corp" } }
    end

    it_behaves_like "tracks an event", TrackEvent::EmploymentInfoSubmitted,
      extra_attributes: -> { { employment_activity_id: kind_of(Integer) } }

    context "when validation fails" do
      before do
        allow_any_instance_of(EmploymentActivity).to receive(:update).and_wrap_original do |original_method, *args, &block|
          instance = original_method.receiver
          instance.errors.add(:employer_name, :blank)
          false
        end
      end

      it_behaves_like "tracks an event", TrackEvent::EmploymentInfoValidationFailed,
        extra_attributes: -> { { employment_activity_id: kind_of(Integer), error_fields: [ "employer_name" ] } }
    end

    it "updates the activity and redirects a generic flow to the first month page" do
      patch :update, params: { id: employment_activity.id, employment_activity: { employer_name: "Updated Corp" } }

      expect(employment_activity.reload.employer_name).to eq("Updated Corp")
      expect(response).to redirect_to(edit_activities_flow_income_employment_month_path(employment_id: employment_activity, id: 0))
    end

    it "redirects to review when from_review is present" do
      patch :update, params: { id: employment_activity.id, from_review: 1, employment_activity: { employer_name: "Updated Corp" } }

      expect(response).to redirect_to(review_activities_flow_income_employment_path(id: employment_activity))
    end

    it "threads from_edit through to the redirect" do
      patch :update, params: { id: employment_activity.id, from_edit: 1, employment_activity: { employer_name: "Updated Corp" } }

      expect(response).to redirect_to(edit_activities_flow_income_employment_month_path(employment_id: employment_activity, id: 0, from_edit: 1))
    end

    it "threads from_edit through the from_review redirect" do
      patch :update, params: { id: employment_activity.id, from_review: 1, from_edit: 1, employment_activity: { employer_name: "Updated Corp" } }

      expect(response).to redirect_to(review_activities_flow_income_employment_path(id: employment_activity, from_edit: 1))
    end

    context "with a tokenized flow" do
      let(:activity_flow) do
        create(
          :activity_flow,
          activity_flow_invitation: create(:activity_flow_invitation),
          volunteering_activities_count: 0,
          work_program_activities_count: 0,
          education_activities_count: 0,
          reporting_window_months: 2
        )
      end

      it "redirects to month selection and preserves from_edit" do
        patch :update, params: {
          id: employment_activity.id,
          from_edit: 1,
          employment_activity: { employer_name: "Updated Corp" }
        }

        expect(response).to redirect_to(
          edit_activities_flow_income_employment_month_selection_path(
            employment_id: employment_activity,
            from_edit: 1
          )
        )
      end
    end

    context "with a one-month tokenized application" do
      let(:activity_flow) do
        create(
          :activity_flow,
          activity_flow_invitation: create(:activity_flow_invitation),
          volunteering_activities_count: 0,
          work_program_activities_count: 0,
          education_activities_count: 0,
          reporting_window_type: "application",
          reporting_window_months: 1
        )
      end

      it "redirects directly to the first month page and preserves from_edit" do
        patch :update, params: {
          id: employment_activity.id,
          from_edit: 1,
          employment_activity: { employer_name: "Updated Corp" }
        }

        expect(response).to redirect_to(
          edit_activities_flow_income_employment_month_path(
            employment_id: employment_activity,
            id: 0,
            from_edit: 1
          )
        )
      end
    end

    it "clears contact fields when self-employed is checked" do
      patch :update, params: {
        id: employment_activity.id,
        employment_activity: { is_self_employed: true, contact_name: "N/A", contact_email: "N/A", contact_phone_number: "N/A" }
      }

      employment_activity.reload
      expect(employment_activity.is_self_employed).to be true
      expect(employment_activity.contact_name).to be_nil
      expect(employment_activity.contact_email).to be_nil
      expect(employment_activity.contact_phone_number).to be_nil
    end
  end

  describe "ensure_review_ready guard" do
    context "when employer_name is blank" do
      let(:employment_activity) do
        create(:employment_activity, activity_flow: activity_flow).tap { |ea| ea.update_column(:employer_name, "") }
      end

      it "redirects to the employer info edit form" do
        get :review, params: { id: employment_activity.id }

        expect(response).to redirect_to(edit_activities_flow_income_employment_path(employment_activity))
      end
    end

    context "when a month record is missing" do
      let(:employment_activity) { create(:employment_activity, activity_flow: activity_flow) }

      it "redirects to the first missing month's hours input" do
        get :review, params: { id: employment_activity.id }

        expect(response).to redirect_to(
          edit_activities_flow_income_employment_month_path(employment_id: employment_activity, id: 0)
        )
      end
    end

    context "when a tokenized activity has no selected months" do
      let(:activity_flow) do
        create(
          :activity_flow,
          activity_flow_invitation: create(:activity_flow_invitation),
          volunteering_activities_count: 0,
          work_program_activities_count: 0,
          education_activities_count: 0,
          reporting_window_months: 2
        )
      end
      let(:employment_activity) { create(:employment_activity, activity_flow: activity_flow) }

      it "redirects to month selection even when a monthly record already exists" do
        create(
          :employment_activity_month,
          employment_activity: employment_activity,
          month: activity_flow.reporting_months.first,
          hours: 10,
          gross_income: 100
        )

        get :review, params: { id: employment_activity.id }

        expect(response).to redirect_to(
          edit_activities_flow_income_employment_month_selection_path(employment_id: employment_activity)
        )
      end
    end

    context "when all data is present" do
      let(:employment_activity) { create(:employment_activity, activity_flow: activity_flow) }

      before do
        activity_flow.reporting_months.each do |month|
          create(:employment_activity_month, employment_activity: employment_activity, month: month.beginning_of_month, hours: 10, gross_income: 100)
        end
      end

      it "renders the review page" do
        get :review, params: { id: employment_activity.id }

        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe "GET #review" do
    let(:perform_tracked_action) { get :review, params: { id: employment_activity.id } }
    let(:tracked_flow) { activity_flow }
    let(:employment_activity) { create(:employment_activity, activity_flow: activity_flow) }

    before do
      activity_flow.reporting_months.each do |month|
        create(:employment_activity_month, employment_activity: employment_activity, month: month.beginning_of_month, hours: 25, gross_income: 500)
      end
    end

    context "when the applicant selects unpaid work" do
      let(:employment_activity) { create(:employment_activity, activity_flow: activity_flow, compensation_type: :unpaid_or_in_kind, contact_email: nil) }
      let(:review_title) { I18n.t("activities.employment.review.unpaid_title", employer_name: employment_activity.employer_name) }

      before { get :review, params: { id: employment_activity.id } }

      it "uses unpaid work in the browser title, review table and comments field" do
        rendered = Capybara.string(response.body)
        expect(rendered).to have_title(review_title)
        expect(rendered).to have_selector("h1", exact_text: review_title, normalize_ws: true)
        work_information = I18n.t("activities.employment.review.unpaid_or_in_kind.work_information")
        table = rendered.find(:table, work_information)
        expect(table).to have_selector("thead th:first-child", exact_text: work_information, normalize_ws: true)
        email_row = table.find("tr", text: I18n.t("activities.employment.review.unpaid_or_in_kind.work_contact_email"))
        expect(email_row).to have_selector("td", exact_text: I18n.t("shared.not_applicable"), normalize_ws: true)
        expect(rendered).to have_field(I18n.t("activities.employment.review.unpaid_or_in_kind.additional_comments_description_unpaid",
          agency_name: I18n.t("shared.agency_full_name.sandbox")))
      end
    end

    context "with an employment-focused flow" do
      before { activity_flow.update!(employment_focused: true) }

      it "shows the hint above the comments field for Employment-focused flows" do
        get :review, params: { id: employment_activity.id }

        rendered = Capybara.string(response.body)
        expect(rendered).to have_selector("h2", text: "Have anything else to share?", exact_text: true)
        expect(rendered).to have_field("Additional comments (optional)")
        expect(rendered).to have_selector('h2 + p#employment-additional-comments-hint',
          text: I18n.t("activities.employment.additional_comments_description", agency_initials: I18n.t("shared.agency_acronym.sandbox")))
        expect(rendered).to have_selector('p#employment-additional-comments-hint + label.text-bold + textarea[aria-describedby="employment-additional-comments-hint"]')
      end

      it "shows the employer and agency comment prompt with a blank line between them" do
        get :review, params: { id: employment_activity.id }

        rendered = Capybara.string(response.body)
        expect(rendered).to have_selector("h1 + p", text: "Review the information you've added for #{employment_activity.employer_name}.")
        expect(rendered).to have_selector("h1 + p br", count: 2)
        expect(rendered).to have_text("If you'd like to provide additional context, add a comment for #{I18n.t('shared.agency_acronym.sandbox')}.")
      end
    end

    it_behaves_like "an activity header controlled by employment focus", :activity_flow, -> { get :review, params: { id: employment_activity.id } }

    it_behaves_like "tracks an event", TrackEvent::EmploymentReviewViewed,
      extra_attributes: -> { { employment_activity_id: kind_of(Integer) } }

    it "renders the review page" do
      get :review, params: { id: employment_activity.id }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(employment_activity.employer_name)
    end

    it "omits the Employment-focused comments hint for Community Engagement" do
      get :review, params: { id: employment_activity.id }

      expect(Capybara.string(response.body)).to have_no_text(I18n.t("activities.employment.additional_comments_description", agency_initials: I18n.t("shared.agency_acronym.sandbox")))
    end

    it "displays employment activity months" do
      get :review, params: { id: employment_activity.id }

      expect(response.body).to include(I18n.t("activities.summary.monthly_details"))
      expect(response.body).to include(I18n.t("activities.employment.review.community_engagement_hours"))
      expect(response.body).to include("25")
      expect(response.body).to include("500")
      rendered = Capybara.string(response.body)
      expect(rendered).to have_text(
        I18n.t("activities.employment.review.description", employer_name: employment_activity.employer_name)
      )
      expect(rendered).to have_text(
        I18n.t(
          "activities.employment.review.additional_comments_description",
          agency_name: I18n.t("shared.agency_full_name.sandbox")
        )
      )
    end

    it "includes an edit link for each month" do
      get :review, params: { id: employment_activity.id }

      expect(response.body).to include(
        edit_activities_flow_income_employment_month_path(employment_id: employment_activity, id: 0, from_review: 1)
      )
    end

    it "gives each month edit link a month-specific accessible name" do
      get :review, params: { id: employment_activity.id }

      month = employment_activity.employment_activity_months.order(:month).first.month
      edit_path = edit_activities_flow_income_employment_month_path(
        employment_id: employment_activity,
        id: 0,
        from_review: 1
      )
      expected_label = I18n.t("shared.edit_month", month: I18n.l(month, format: :month_year))

      links = Capybara.string(response.body).all("a[href='#{edit_path}']")

      expect(links.size).to eq(2)
      expect(links).to all(have_text(I18n.t("activities.hub.edit")))
      expect(links.map { |link| link["aria-label"] }).to all(eq(expected_label))
    end

    context "with selected months" do
      let(:activity_flow) do
        create(
          :activity_flow,
          activity_flow_invitation: create(:activity_flow_invitation),
          volunteering_activities_count: 0,
          work_program_activities_count: 0,
          education_activities_count: 0,
          reporting_window_months: 3
        )
      end

      it "displays only selected months in chronological order" do
        first_month, second_month, third_month = activity_flow.reporting_months
        employment_activity.update!(selected_months: [ third_month, first_month ])
        employment_activity.employment_activity_months.delete_all
        [ third_month, second_month, first_month ].each do |month|
          create(
            :employment_activity_month,
            employment_activity: employment_activity,
            month: month,
            hours: 25,
            gross_income: 500
          )
        end

        get :review, params: { id: employment_activity.id }

        rendered = Capybara.string(response.body)
        first_month_label = I18n.l(first_month, format: :month_year)
        second_month_label = I18n.l(second_month, format: :month_year)
        third_month_label = I18n.l(third_month, format: :month_year)
        expect(rendered).to have_text(first_month_label)
        expect(rendered).to have_text(third_month_label)
        expect(response.body.index(first_month_label)).to be < response.body.index(third_month_label)
        expect(rendered).to have_no_text(second_month_label)
      end
    end

    context "when reviewing unpaid or in-kind work" do
      let(:activity_flow) do
        create(
          :activity_flow,
          activity_flow_invitation: create(:activity_flow_invitation),
          reporting_window_months: 3
        )
      end
      let(:employment_activity) do
        create(:employment_activity, activity_flow: activity_flow, compensation_type: :unpaid_or_in_kind)
      end

      it "displays selected months and CE hours without income" do
        first_month, second_month, third_month = activity_flow.reporting_months
        employment_activity.update!(selected_months: [ third_month, first_month ])
        employment_activity.employment_activity_months.find_by!(month: third_month).update!(hours: 40)

        get :review, params: { id: employment_activity.id }

        rendered = Capybara.string(response.body)
        table = rendered.find("table.activity-review-hours-table")
        rows = table.all("tbody tr")
        hours_label = I18n.t("activities.employment.review.community_engagement_hours")
        expect(rendered).to have_text(
          I18n.t("activities.employment.review.unpaid_or_in_kind.description", employer_name: employment_activity.employer_name)
        )
        expect(rendered).to have_selector("h2", text: I18n.t("activities.employment.review.unpaid_or_in_kind.work_hours"))
        expect(rows.length).to eq(2)
        expect(rows[0]).to have_text(I18n.l(first_month, format: :month_year))
        expect(rows[0]).to have_selector("td[data-label='#{hours_label}']", text: ApplicationHelper.format_decimal_amount(25))
        expect(rows[1]).to have_text(I18n.l(third_month, format: :month_year))
        expect(rows[1]).to have_selector("td[data-label='#{hours_label}']", text: ApplicationHelper.format_decimal_amount(40))
        expect(table).to have_no_text(I18n.l(second_month, format: :month_year))
        expect(table).to have_no_text(I18n.t("activities.employment.review.gross_income"))
        expect(table).to have_no_text(ActiveSupport::NumberHelper.number_to_currency(500))
      end

      it "gives each month edit link a month-specific accessible name" do
        first_month, _second_month, third_month = activity_flow.reporting_months
        employment_activity.update!(selected_months: [ third_month, first_month ])

        get :review, params: { id: employment_activity.id }

        table = Capybara.string(response.body).find("table.activity-review-hours-table")
        links = table.all("a.usa-link")
        expected_labels = [ first_month, third_month ].map do |month|
          I18n.t("shared.edit_month", month: I18n.l(month, format: :month_year))
        end

        expect(links.size).to eq(4)
        expect(links.map { |link| link["aria-label"] }).to eq(expected_labels.flat_map { |label| [ label, label ] })
        expect(links).to all(have_text(I18n.t("activities.hub.edit")))
      end
    end

    context "with previously uploaded documents" do
      before do
        Rails.application.config.active_storage.service = :local
        employment_activity.document_uploads.attach(
          io: StringIO.new("%PDF-1.4"),
          filename: "verification.pdf",
          content_type: "application/pdf"
        )
      end

      it "renders the uploaded documents section with an edit link" do
        get :review, params: { id: employment_activity.id }

        expect(response.body).to include(I18n.t("activities.document_uploads.heading", document_count: 1))
        expect(response.body).to include("verification.pdf")
        expect(response.body).to include(
          new_activities_flow_income_employment_document_upload_path(employment_id: employment_activity, from_review: 1)
        )
        expect(response.body).not_to include(I18n.t("activities.document_uploads.remove_file"))
      end
    end

    context "without uploaded documents" do
      it "does not render the uploaded documents heading" do
        get :review, params: { id: employment_activity.id }

        expect(response.body).not_to include(I18n.t("activities.document_uploads.heading", document_count: 0))
      end
    end
  end

  describe "PATCH #save_review" do
    let(:employment_activity) { create(:employment_activity, activity_flow: activity_flow) }
    let(:tracked_flow) { activity_flow }
    let(:perform_tracked_action) do
      patch :save_review, params: { id: employment_activity.id, employment_activity: { additional_comments: "" } }
    end

    before do
      activity_flow.reporting_months.each do |month|
        create(:employment_activity_month, employment_activity: employment_activity, month: month.beginning_of_month, hours: 10, gross_income: 100)
      end
    end

    it_behaves_like "tracks an event", TrackEvent::EmploymentReviewSubmitted,
      extra_attributes: -> { { employment_activity_id: kind_of(Integer) } }

    it "saves additional comments and redirects to the hub" do
      patch :save_review, params: { id: employment_activity.id, employment_activity: { additional_comments: "Some notes" } }

      expect(employment_activity.reload.additional_comments).to eq("Some notes")
      expect(response).to redirect_to(activities_flow_root_path)
    end

    it "publishes the new activity and queues the added alert" do
      employment_activity.update!(draft: true)

      patch :save_review, params: { id: employment_activity.id, employment_activity: { additional_comments: "" } }

      expect(employment_activity.reload.draft).to be(false)
      expect(flash[:activity_added]).to eq(:employment)
    end

    it "does not queue the added alert when saving an existing activity" do
      patch :save_review, params: { id: employment_activity.id, from_edit: 1, employment_activity: { additional_comments: "Updated notes" } }

      expect(flash[:activity_added]).to be_nil
    end
  end
end
