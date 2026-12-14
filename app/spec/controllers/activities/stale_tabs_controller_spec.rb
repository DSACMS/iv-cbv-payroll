require "rails_helper"

RSpec.describe Activities::StaleTabsController, type: :controller do
  include_context "activity_hub"

  render_views

  describe "GET #show" do
    it "renders the stale tab page" do
      get :show

      expect(response).to have_http_status(:ok)
      expect(response.body).to have_content(I18n.t("activities.stale_tabs.show.title"))
    end

    it_behaves_like "tracks an event", TrackEvent::ApplicantAccessedStaleTabPage
  end

  context "when the activity hub is disabled" do
    it "redirects away" do
      stub_environment_variable("ACTIVITY_HUB_ENABLED", "false") do
        get :show
      end

      expect(response).not_to have_http_status(:ok)
    end
  end
end
