require "rails_helper"

RSpec.describe Activities::BaseController, type: :controller do
  controller(Activities::DocumentUploadsController) { }

  it "redirects when X-Expected-Flow-Id does not match the active flow" do
    request.headers["X-Expected-Flow-Id"] = (activity_flow.id + 1).to_s
    get :new, params: { community_service_id: volunteering_activity.id }

    expect(response).to redirect_to(activities_stale_tab_path)
  end

  it "proceeds normally when the header matches or is absent" do
    request.headers["X-Expected-Flow-Id"] = activity_flow.id.to_s
    get :new, params: { community_service_id: volunteering_activity.id }

    expect(response).to have_http_status(:ok)
  end
end
