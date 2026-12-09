require "rails_helper"

RSpec.describe Activities::StaleTabController, type: :controller do
  include_context "activity_hub"

  render_views

  describe "GET #show" do
    it "renders the stale tab page" do
      get :show

      expect(response).to have_http_status(:ok)
      expect(response.body).to have_content(I18n.t("activities.stale_tab.show.title"))
    end

    it_behaves_like "tracks an event", TrackEvent::ApplicantAccessedStaleTabPage
  end

  context "when the activity hub is disabled" do
    it "redirects away" do
      
    end
  end
end