require "rails_helper"

RSpec.describe "Opening a second CE invitation", :js, type: :feature do
  include E2e::TestHelpers
  include_context "activity_hub"

  let(:first) { create(:activity_flow_invitation) }
  let(:incoming) { create(:activity_flow_invitation, cbv_applicant: create(:cbv_applicant, first_name: "Alex", last_name: "Rivera")) }
  let(:entry_title) { I18n.t("activities.entries.show.title", benefit: "Medicaid") }
  let(:warning_title) { I18n.t("activities.overrides.show.title", invitation_type: I18n.t("activities.overrides.show.community_engagement")) }

  it "shows the override warning when a second tab opens another member’s link" do
    visit activities_flow_start_path(token: first.auth_token)
    verify_page(page, title: entry_title)

    within_window(open_new_window) do
      visit activities_flow_start_path(token: incoming.auth_token)
      verify_page(page, title: warning_title)
      expect(page).to have_current_path(activities_flow_override_path(token: incoming.auth_token))
    end
  end
end
