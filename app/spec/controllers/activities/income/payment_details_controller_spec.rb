require "rails_helper"

RSpec.describe Activities::Income::PaymentDetailsController do
  include PinwheelApiHelper
  include ArgyleApiHelper

  include_context "activity_hub"

  describe "#show" do
    render_views

    let(:account_id) { "03e29160-f7e7-4a28-b2d8-813640e030d3" }
    let(:flow) { create(:activity_flow) }

    before do
      session[:flow_id] = flow.id
      session[:flow_type] = :activity
    end

    context "for a Pinwheel account" do
      let!(:payroll_account) do
        create(
          :payroll_account,
          :pinwheel_fully_synced,
          flow: flow,
          aggregator_account_id: account_id,
        )
      end

      before do
        pinwheel_stub_request_identity_response
        pinwheel_stub_request_end_user_accounts_response
        pinwheel_stub_request_end_user_account_response
        pinwheel_stub_request_platform_response
        pinwheel_stub_request_income_metadata_response
        pinwheel_stub_request_employment_info_response
        pinwheel_stub_request_end_user_paystubs_response
      end

      it_behaves_like "an activity header controlled by employment focus", :flow, -> { get :show, params: { user: { account_id: account_id } } }


      it "renders properly" do
        get :show, params: { user: { account_id: account_id } }

        expect(response).to be_successful
        page = Capybara.string(response.body)
        expect(page).to have_css("h2", text: I18n.t("shared.table_headers.employer_information"))
        expect(response.body).to include(I18n.t("components.report.monthly_summary_table.activity.community_engagement_hours"))
        expect(response.body).to include(I18n.t("components.report.monthly_summary_table.activity.payment_information"))
      end

      it "renders the employment-focused tables before additional comments" do
        flow.update!(employment_focused: true, reporting_window_months: 3)

        get :show, params: { user: { account_id: account_id } }

        page = Capybara.string(response.body)
        headings = page.all("h2").map(&:text)
        expect(headings.first(3)).to eq([ "Employment information", "Monthly details", "Have anything else to share?" ])
        expect(page).to have_selector("table", count: 2)
        expect(page).to have_text("Compensation amount")
        expect(page).to have_text("Hours worked")
        expect(page).to have_field("payroll_account_additional_information")
        expect(page).to have_no_text("Community engagement hours")
      end

      context "for a non-employment-focused CE flow" do
        before { flow.update!(employment_focused: false) }

        it "omits the Employment-focused comments hint" do
          get :show, params: { user: { account_id: account_id } }

          expect(Capybara.string(response.body)).to have_no_text(I18n.t("activities.employment.additional_comments_description", agency_initials: I18n.t("shared.agency_acronym.sandbox")))
        end
      end

      context "for an employment_focused activity" do
        before { flow.update!(employment_focused: true) }

        it "shows the hint above the comments field for Employment-focused flows" do
          get :show, params: { user: { account_id: account_id } }

          rendered = Capybara.string(response.body)
          expect(rendered).to have_selector("h2", text: "Have anything else to share?", exact_text: true)
          expect(rendered).to have_field("Additional comments (optional)")
          expect(rendered).to have_selector('p#employment-additional-information-hint',
            text: I18n.t("activities.employment.additional_comments_description", agency_initials: I18n.t("shared.agency_acronym.sandbox")))
          expect(rendered).to have_selector('p#employment-additional-information-hint + label.text-bold + textarea[aria-describedby="employment-additional-information-hint"]')
        end

        it "omits the community engagement report description for a single month" do
          flow.update!(reporting_window_months: 1)
          get :show, params: { user: { account_id: account_id } }

          page = Capybara.string(response.body)
          expect(page).to have_text("Please review your information.")
          expect(page).to have_no_text("This will be included in your community engagement report.")
        end

        it "omits the community engagement report description for multiple months" do
          flow.update!(reporting_window_months: 3)
          get :show, params: { user: { account_id: account_id } }

          page = Capybara.string(response.body)
          expect(page).to have_text("Please review your information.")
          expect(page).to have_no_text("This will be included in your community engagement report.")
        end
      end

      context "for a standard CE activity" do
        before { flow.update!(employment_focused: false) }

        it "includes the community engagement report description for a single month" do
          flow.update!(reporting_window_months: 1)
          get :show, params: { user: { account_id: account_id } }

          page = Capybara.string(response.body)
          expect(page).to have_text("Please review your information.")
          expect(page).to have_text("This will be included in your community engagement report.")
        end

        it "includes the community engagement report description for multiple months" do
          flow.update!(reporting_window_months: 3)
          get :show, params: { user: { account_id: account_id } }

          page = Capybara.string(response.body)
          expect(page).to have_text("Please review your information.")
          expect(page).to have_text("This will be included in your community engagement report.")
        end
      end

      it "renders the activity flow header with exit button and back link" do
        get :show, params: { user: { account_id: account_id } }

        expect(response.body).to include(I18n.t("activities.employment.title_singular"))
        expect(response.body).to include("exit-confirmation-modal")
        expect(response.body).to include("back-nav")
      end

      it "shows job count when multiple employments are selected" do
        argyle_account_id = ArgyleApiHelper::BOB_ACCOUNT_ID
        argyle_payroll_account = create(
          :payroll_account,
          :argyle_fully_synced,
          flow: flow,
          aggregator_account_id: argyle_account_id
        )

        # Create multiple employments for the same account
        ActivityFlowEmploymentSummary.create!(activity_flow: flow, payroll_account: argyle_payroll_account, employment_id: "emp_1", selected: true)
        ActivityFlowEmploymentSummary.create!(activity_flow: flow, payroll_account: argyle_payroll_account, employment_id: "emp_2", selected: true)

        argyle_stub_request_identities_response("multi_employment")
        argyle_stub_request_paystubs_response("bob")
        argyle_stub_request_gigs_response("bob")
        argyle_stub_request_account_response("bob")

        get :show, params: { user: { account_id: argyle_account_id } }

        expect(response.body).to include("Job 1 of 2")
        expect(response.body).to include("Job 2 of 2")
      end

      it "describes a multi-month reporting window with month labels" do
        get :show, params: { user: { account_id: account_id } }

        start_month = I18n.l(flow.reporting_window_range.begin, format: :month_year)
        end_month = I18n.l(flow.reporting_window_range.end, format: :month_year)

        expect(response.body).to include("We have gathered your records from #{start_month} to #{end_month}.")
      end

      it "describes a single-month reporting window with one month label" do
        flow.update!(reporting_window_months: 1)

        get :show, params: { user: { account_id: account_id } }

        month = I18n.l(flow.reporting_window_range.begin, format: :month_year)
        expect(response.body).to include("We have gathered your records for #{month}.")
      end

      it "tracks viewed payment details with activity_flow_id" do
        expect(controller).to receive(:track_event).with(TrackEvent::ApplicantViewedPaymentDetails, anything).and_call_original
        allow(EventTrackingJob).to receive(:perform_later).with(TrackEvent::CbvPageView, anything, anything)
        expect(EventTrackingJob).to receive(:perform_later).with(TrackEvent::ApplicantViewedPaymentDetails, anything, hash_including(
          activity_flow_id: flow.id,
          invitation_id: flow.activity_flow_invitation_id,
          aggregator_account_id: payroll_account.id,
          employment_count: 1,
          has_employment_data: true,
          has_paystubs_data: true,
          has_income_data: true
        ))

        get :show, params: { user: { account_id: account_id } }
      end
    end

    context "for Argyle Bob (a Gig worker)" do
      let(:account_id) { ArgyleApiHelper::BOB_ACCOUNT_ID }

      before do
        create(
          :payroll_account,
          :argyle_fully_synced,
          flow: flow,
          aggregator_account_id: account_id
        )

        argyle_stub_request_identities_response("bob")
        argyle_stub_request_paystubs_response("bob")
        argyle_stub_request_gigs_response("bob")
        argyle_stub_request_account_response("bob")
        get :show, params: { user: { account_id: account_id } }
      end

      it "renders successfully" do
        expect(response).to be_successful
        expect(response.body).to include(I18n.t("components.report.monthly_summary_table.activity.gross_income"))
        expect(response.body).to include(I18n.t("components.report.monthly_summary_table.activity.mileage_expenses"))
        expect(response.body).to include(I18n.t("components.report.monthly_summary_table.activity.community_engagement_hours"))
      end
    end

    context "for an Argyle W2 user like Kim but who has no data" do
      let(:account_id) { ArgyleApiHelper::KIM_ACCOUNT_ID }

      before do
        create(
          :payroll_account,
          :argyle_fully_synced,
          flow: flow,
          aggregator_account_id: account_id
        )

        argyle_stub_request_identities_response("kim")
        argyle_stub_request_paystubs_response("empty")
        argyle_stub_request_gigs_response("empty")
        argyle_stub_request_account_response("kim")
        get :show, params: { user: { account_id: account_id } }
      end

      it "renders successfully" do
        expect(response).to be_successful
        expect(response.body).to have_text(I18n.t("activities.income.payment_details.show.none_found"))
      end

      it "describes the missing income range with month labels" do
        start_month = I18n.l(flow.reporting_window_range.begin, format: :month_year)
        end_month = I18n.l(flow.reporting_window_range.end, format: :month_year)

        expect(response.body).to include("between #{start_month} and #{end_month}")
      end
    end
  end

  describe "#update" do
    let(:account_id) { "03e29160-f7e7-4a28-b2d8-813640e030d3" }
    let(:comment) { "This is a test comment" }
    let(:old_comment) { "Old comment" }
    let(:flow) { create(:activity_flow) }
    let!(:payroll_account) do
      create(
        :payroll_account,
        :pinwheel_fully_synced,
        flow: flow,
        aggregator_account_id: account_id,
        additional_information: old_comment,
      )
    end

    before do
      session[:flow_id] = flow.id
      session[:flow_type] = :activity
    end

    it "updates the account comment" do
      expect do
        patch :update, params: {
          user: { account_id: account_id },
          payroll_account: { additional_information: comment }
        }
      end.to change { payroll_account.reload.additional_information }
        .from(old_comment)
        .to(comment)
    end

    it "publishes the new payroll account and queues the added alert" do
      payroll_account.update!(draft: true)

      patch :update, params: {
        user: { account_id: account_id },
        payroll_account: { additional_information: comment }
      }

      expect(payroll_account.reload.draft).to be(false)
      expect(flash[:activity_added]).to eq(:employment)
    end

    it "does not queue the added alert when saving an existing payroll account" do
      patch :update, params: {
        user: { account_id: account_id },
        payroll_account: { additional_information: comment }
      }

      expect(flash[:activity_added]).to be_nil
    end

    it "tracks saved payment details with activity_flow_id" do
      expect(controller).to receive(:track_event).with(TrackEvent::ApplicantSavedPaymentDetails, anything).and_call_original
      allow(EventTrackingJob).to receive(:perform_later).with("CbvPageView", anything, anything)
      expect(EventTrackingJob).to receive(:perform_later).with("ApplicantSavedPaymentDetails", anything, hash_including(
        activity_flow_id: flow.id,
        invitation_id: flow.activity_flow_invitation_id,
        additional_information_length: comment.length
      ))

      patch :update, params: {
        user: { account_id: account_id },
        payroll_account: { additional_information: comment }
      }
    end

    it "does not track saving an inaccessible payroll account" do
      expect(EventTrackingJob).not_to receive(:perform_later).with(TrackEvent::ApplicantSavedPaymentDetails, anything, anything)

      patch :update, params: { user: { account_id: "another-account" }, payroll_account: { additional_information: comment } }
    end
  end
end
