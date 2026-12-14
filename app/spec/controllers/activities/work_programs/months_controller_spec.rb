require "rails_helper"

RSpec.describe Activities::WorkPrograms::MonthsController, type: :controller do
  include_context "activity_hub"

  render_views

  let(:activity_flow) { create(:activity_flow, volunteering_activities_count: 0, work_program_activities_count: 0, education_activities_count: 0, reporting_window_months: 1) }
  let(:work_program_activity) { create(:work_program_activity, activity_flow: activity_flow) }

  before do
    allow(controller).to receive(:track_event).and_call_original
    session[:flow_id] = activity_flow.id
    session[:flow_type] = :activity
  end

  describe "GET #edit" do
    it "tracks the month view and enables shared header tracking" do
      get :edit, params: { work_program_id: work_program_activity.id, id: 0 }

      expect(controller).to have_received(:track_event).with(TrackEvent::WorkProgramMonthViewed,
        work_program_activity_id: work_program_activity.id, month_index: 0,
        month: I18n.l(activity_flow.reporting_months.first, format: :month_year))
      expect(Capybara.string(response.body)).to have_selector('[data-activity-flow-header-track-event-prefix-value="WorkProgram"]')
    end

    it "redirects to month 0 for an out-of-range month index" do
      get :edit, params: { work_program_id: work_program_activity.id, id: 99 }

      expect(controller).not_to have_received(:track_event)
      expect(response).to redirect_to(edit_activities_flow_work_program_month_path(work_program_id: work_program_activity, id: 0))
    end
  end

  describe "PATCH #update" do
    it "redirects to document upload on a single-month flow when hours are positive" do
      patch :update, params: { work_program_id: work_program_activity.id, id: 0, work_program_activity_month: { hours: 12.5 } }

      expect(work_program_activity.activity_months.sole.hours).to eq(12.5)
      expect(controller).to have_received(:track_event).once.with(TrackEvent::WorkProgramMonthSubmitted, hash_including(work_program_activity_id: work_program_activity.id, month_index: 0))
      expect(response).to redirect_to(new_activities_flow_work_program_document_upload_path(work_program_id: work_program_activity.id))
    end

    it "returns an error on a single-month flow when no-hours checkbox is selected" do
      patch :update, params: { work_program_id: work_program_activity.id, id: 0, no_hours: "1" }

      expect(controller).to have_received(:track_event).once.with(TrackEvent::WorkProgramMonthValidationFailed, hash_including(error_fields: %w[hours], month_index: 0))
      expect(response).to have_http_status(:unprocessable_content)
      expect(assigns(:back_url)).to be_present
      expect(response.body).to include("back-nav")
      expect(Capybara.string(response.body)).to have_selector("#work_program_activity_month_hours_error",
        text: I18n.t("activities.work_programs.hours_input.field_error"))
      expect(Capybara.string(response.body)).to have_no_selector(".usa-alert--error")
    end

    context "with multiple reporting months" do
      let(:activity_flow) { create(:activity_flow, volunteering_activities_count: 0, work_program_activities_count: 0, education_activities_count: 0, reporting_window_months: 3) }

      it "advances to the next month when hours are blank" do
        patch :update, params: { work_program_id: work_program_activity.id, id: 0, work_program_activity_month: { hours: "" } }

        expect(response).to redirect_to(edit_activities_flow_work_program_month_path(work_program_id: work_program_activity, id: 1))
      end

      it "stores 0 hours when no-hours checkbox is selected and advances" do
        patch :update, params: { work_program_id: work_program_activity.id, id: 0, no_hours: "1" }

        first_month = activity_flow.reporting_months.first.beginning_of_month
        expect(work_program_activity.work_program_activity_months.find_by(month: first_month)&.hours).to eq(0)
        expect(response).to redirect_to(edit_activities_flow_work_program_month_path(work_program_id: work_program_activity, id: 1))
      end

      it "requires at least one month with hours > 0 by the final month" do
        create(:work_program_activity_month, work_program_activity: work_program_activity, month: activity_flow.reporting_months.first, hours: 0)
        create(:work_program_activity_month, work_program_activity: work_program_activity, month: activity_flow.reporting_months.second, hours: 0)

        patch :update, params: { work_program_id: work_program_activity.id, id: 2, no_hours: "1" }

        expect(response).to have_http_status(:unprocessable_content)
        expect(Capybara.string(response.body)).to have_selector("#work_program_activity_month_hours_error",
          text: I18n.t("activities.work_programs.hours_input.field_error"))
        expect(Capybara.string(response.body)).to have_no_selector(".usa-alert--error")
        expect(work_program_activity.activity_months.count).to eq(2)
      end

      it "allows final month save when another month has hours" do
        create(:work_program_activity_month, work_program_activity: work_program_activity, month: activity_flow.reporting_months.first, hours: 12)
        create(:work_program_activity_month, work_program_activity: work_program_activity, month: activity_flow.reporting_months.second, hours: 0)

        patch :update, params: { work_program_id: work_program_activity.id, id: 2, no_hours: "1" }

        expect(response).to redirect_to(new_activities_flow_work_program_document_upload_path(work_program_id: work_program_activity.id))
      end
    end

    context "when editing from review" do
      let(:activity_flow) { create(:activity_flow, volunteering_activities_count: 0, work_program_activities_count: 0, education_activities_count: 0, reporting_window_months: 3) }

      it "redirects back to the review page" do
        create(:work_program_activity_month, work_program_activity: work_program_activity, month: activity_flow.reporting_months.second, hours: 10)

        patch :update, params: { work_program_id: work_program_activity.id, id: 0, from_review: 1, work_program_activity_month: { hours: 15 } }

        expect(response).to redirect_to(review_activities_flow_work_program_path(id: work_program_activity))
      end
    end
  end
end
