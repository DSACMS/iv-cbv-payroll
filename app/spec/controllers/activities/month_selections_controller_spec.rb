require "rails_helper"

RSpec.describe Activities::MonthSelectionsController, type: :controller do
  include_context "activity_hub"

  render_views

  let(:activity_flow) do
    create(:activity_flow,
      activity_flow_invitation: create(:activity_flow_invitation),
      volunteering_activities_count: 0,
      work_program_activities_count: 0,
      education_activities_count: 0,
      reporting_window_months: 3)
  end
  let(:first_month) { activity_flow.reporting_months.first }
  let(:last_month) { activity_flow.reporting_months.last }
  let(:volunteering_activity) do
    create(:volunteering_activity, activity_flow: activity_flow, selected_months: [ first_month, last_month ])
  end

  before do
    session[:flow_id] = activity_flow.id
    session[:flow_type] = :activity
    create(:volunteering_activity_month, volunteering_activity: volunteering_activity, month: first_month, hours: 15)
    create(:volunteering_activity_month, volunteering_activity: volunteering_activity, month: last_month, hours: 20)
  end

  describe "GET #edit" do
    let(:months_required_text) do
      "#{I18n.t("activities.hub.months_required_label")} #{I18n.t("activities.hub.months_required_any", count: activity_flow.required_month_count)}"
    end

    context "with a community service activity" do
      before { get :edit, params: { community_service_id: volunteering_activity.id } }

      it "shows how many months can be chosen from the reporting period" do
        expect(Capybara.string(response.body)).to have_selector("p", text: months_required_text, exact_text: true, normalize_ws: true)
      end

      context "with an invitation for the last complete month" do
        let(:activity_flow) do
          create(:activity_flow, activity_flow_invitation: create(:activity_flow_invitation, verification_range: "last_complete_month"))
        end

        it "hides the months required" do
          expect(response).to have_http_status(:ok)
          expect(Capybara.string(response.body)).to have_no_text(I18n.t("activities.hub.months_required_label"))
        end
      end
    end

    context "with a work program activity" do
      let(:work_program_activity) { create(:work_program_activity, activity_flow: activity_flow, selected_months: []) }

      before { get :edit, params: { work_program_id: work_program_activity.id } }

      it "shows how many months can be chosen from the reporting period" do
        expect(Capybara.string(response.body)).to have_selector("p", text: months_required_text, exact_text: true, normalize_ws: true)
      end
    end
  end

  it "keeps hours only for months that are still selected" do
    patch :update, params: {
      community_service_id: volunteering_activity.id,
      from_edit: 1,
      volunteering_activity: { selected_months: [ "", last_month.iso8601 ] }
    }

    expect(volunteering_activity.reload.selected_months).to eq([ last_month ])
    expect(volunteering_activity.activity_months.sole).to have_attributes(month: last_month, hours: 20)
    expect(response).to redirect_to(edit_activities_flow_community_service_month_path(
      community_service_id: volunteering_activity, id: 0, from_edit: 1))
  end
end
