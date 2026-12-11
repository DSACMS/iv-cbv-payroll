require "rails_helper"
require "timeout"

RSpec.describe "Concurrent activity overrides", type: :request do
  include_context "activity_hub"
  self.use_transactional_tests = false

  let(:applicant) { create(:cbv_applicant, client_agency_id: "sandbox") }
  let(:invitation) { create(:activity_flow_invitation, cbv_applicant: applicant) }
  let(:override_path) { activities_flow_override_path(token: invitation.auth_token) }
  let(:tabs) { Array.new(2) { ActionDispatch::Integration::Session.new(Rails.application) } }
  let(:ready) { Queue.new }
  let(:release) { Queue.new }
  let(:workers) { [] }

  before do
    tabs.first.get activities_flow_start_path(token: invitation.auth_token)
    tabs.first.get override_path
    tabs.first.cookies.to_hash.each { |name, value| tabs.last.cookies[name] = value }

    # Both requests arrive with the original cookie before either can replace the report.
    allow_any_instance_of(ActivityFlowInvitation).to receive(:lock!).and_wrap_original do |lock, *args|
      ready << true
      release.pop
      lock.call(*args)
    end
  end

  after do
    workers.each { |worker| worker.kill if worker.alive? }
    workers.each(&:join)
    invitation.activity_flows.destroy_all
    invitation.destroy!
    applicant.destroy!
  end

  it "returns cookies that open the same replacement report in either response order" do
    form = Capybara.string(tabs.first.response.body).find_button(I18n.t("activities.overrides.show.confirm")).ancestor("form")
    confirmation = form.find("input[name='confirmation']", visible: :all).value
    tabs.each do |tab|
      workers << Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          tab.post form[:action], params: { confirmation: confirmation }
        end
      end
    end

    Timeout.timeout(15) do
      2.times { ready.pop }
      2.times { release << true }
      workers.each(&:value)
    end

    replacement = invitation.activity_flows.sole
    expect(replacement.replaced_flow_id).to be_present
    tabs.each do |tab|
      expect(URI(tab.response.location).path).to eq(activities_flow_entry_path)
      tab.follow_redirect!
      expect(tab.response).to have_http_status(:ok)
      expect(tab.request.session[:flow_id]).to eq(replacement.id)
    end
  end
end
