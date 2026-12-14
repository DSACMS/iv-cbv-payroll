require "rails_helper"

RSpec.describe Activities::DocumentUploadsController, type: :controller do
  include_context "activity_hub"

  render_views

  let(:activity_flow) do
    create(
      :activity_flow,
      activity_flow_invitation: create(:activity_flow_invitation),
      volunteering_activities_count: 0,
      work_program_activities_count: 0,
      education_activities_count: 0,
      reporting_window_months: 1
    )
  end
  let(:volunteering_activity) { create(:volunteering_activity, activity_flow: activity_flow) }

  before do
    Rails.application.config.active_storage.service = :local
    session[:flow_id] = activity_flow.id
    session[:flow_type] = :activity
    allow_any_instance_of(ActionView::Base).to receive(:stylesheet_link_tag).and_return("")
    allow_any_instance_of(ActionView::Base).to receive(:javascript_include_tag).and_return("")
    allow_any_instance_of(ActionView::Base).to receive(:image_tag).and_return("")
    allow_any_instance_of(ActionView::Base).to receive(:asset_path).and_wrap_original do |original, source, *args|
      if source.to_s.start_with?("@uswds/uswds/dist/img/sprite.svg")
        "/assets/sprite.svg"
      else
        original.call(source, *args)
      end
    end
    allow_any_instance_of(ActivityFlowHeaderComponent).to receive(:asset_path).and_return("/assets/sprite.svg")
    allow_any_instance_of(DocumentUploadsComponent).to receive(:asset_path).and_return("/assets/sprite.svg")
    allow_any_instance_of(LinkWithIconComponent).to receive(:asset_path).and_return("/assets/sprite.svg")
  end

  describe "Activities::BaseController#redirect_if_stale_tab" do
    it "redirects to the stale tab when X-Expected-Flow-Id does not match the active flow" do
      request.headers["X-Expected-Flow-Id"] = (activity_flow.id + 1).to_s
      get :new, params: { community_service_id: volunteering_activity.id }

      expect(response).to redirect_to(activities_flow_stale_tab_path(client_agency_id: activity_flow.cbv_applicant.client_agency_id))
    end

    it "proceeds normally when the header matches the active flow" do
      request.headers["X-Expected-Flow-Id"] = activity_flow.id.to_s
      get :new, params: { community_service_id: volunteering_activity.id }

      expect(response).to have_http_status(:ok)
    end

    it "proceeds normally when the header is absent" do
      get :new, params: { community_service_id: volunteering_activity.id }

      expect(response).to have_http_status(:ok)
    end

    context "when the flow is not tokenized" do
      let(:activity_flow) do
        create(
          :activity_flow,
          volunteering_activities_count: 0,
          work_program_activities_count: 0,
          education_activities_count: 0,
          reporting_window_months: 1
        )
      end

      it "does not enforce the header, per this feature's tokenized-only scope" do
        request.headers["X-Expected-Flow-Id"] = (activity_flow.id + 1).to_s
        get :new, params: { community_service_id: volunteering_activity.id }

        expect(response).to have_http_status(:ok)
      end
    end
  end
end
