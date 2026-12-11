require "rails_helper"
RSpec::Matchers.define_negated_matcher :not_change, :change

RSpec.describe Activities::EntriesController do
  include_context "activity_hub"

  let(:flow) { create(:activity_flow) }

  render_views

  describe '#show' do
    context "with generic link" do
      it 'sets session flow type and id' do
        get :show, params: { client_agency_id: 'sandbox' }
        reporting_for_label = I18n.t("activities.reporting_for.text_html", name: "").strip
        expect(Capybara.string(response.body)).to have_no_text(reporting_for_label)
        expect(session[:flow_type]).to eq(:activity)
        expect(session[:flow_id]).to be_present
      end

      context 'when a previous flow exists for the same device' do
        before do
          cookies.permanent.signed[:device_id] = "test-device-id"
          create(:activity_flow, cbv_applicant: flow.cbv_applicant, device_id: "test-device-id")
        end

        it "creates a new applicant" do
          expect {
            get :show, params: { client_agency_id: 'sandbox' }
          }.to change(CbvApplicant, :count).by(1)

          expect(session[:flow_type]).to eq(:activity)
          expect(session[:flow_id]).to be_truthy
        end
      end

      context "when no previous flow exists for the device" do
        it "creates a new activity flow and sets it in the session" do
          request.host = ENV["SANDBOX_DOMAIN_NAME"]

          expect {
            get :show
          }.to change(ActivityFlow, :count).by(1)
            .and change(CbvApplicant, :count).by(1)

          expect(session[:flow_id]).to be_present
          flow = ActivityFlow.find(session[:flow_id])
          expect(flow.cbv_applicant_id).to be_present
          expect(flow.cbv_applicant).to be_persisted
          expect(flow.cbv_applicant.client_agency_id).to eq("sandbox")
        end

        context "when accessing via incorrect subdomain" do
          it "redirects to 404 page when domain doesn't match any agency" do
            request.host = "sandbox.localhost"

            get :show

            expect(response).to redirect_to("/404")
          end
        end
      end
    end

    context "with tokenized link" do
      let(:invitation) { create(:activity_flow_invitation) }

      context "for Louisiana" do
        let(:invitation) { create(:activity_flow_invitation, client_agency_id: "la_ldh") }

        before { create(:activity_flow, activity_flow_invitation: invitation, completed_at: Time.current) }

        it "rejects a used CE link using the configured policy" do
          expect { get :show, params: { token: invitation.auth_token } }.not_to change(ActivityFlow, :count)

          expect(response).to redirect_to(activities_flow_expired_invitation_path(client_agency_id: "la_ldh"))
        end

        context "for Employment" do
          let(:invitation) { create(:activity_flow_invitation, client_agency_id: "la_ldh", employment_focused: true) }

          it "rejects a used Employment link using the configured policy" do
            expect { get :show, params: { token: invitation.auth_token } }.not_to change(ActivityFlow, :count)

            expect(response).to redirect_to(activities_flow_expired_invitation_path(client_agency_id: "la_ldh"))
          end
        end
      end

      context "when the invitation expires naturally" do
        let(:agency) { Rails.application.config.client_agencies["sandbox"] }
        let(:invitation) do
          create(:activity_flow_invitation, created_at: (agency.invitation_valid_days + 1).days.ago)
        end

        it "redirects to the CE expired-link page without creating a flow" do
          expect { get :show, params: { token: invitation.auth_token } }.not_to change(ActivityFlow, :count)

          expect(response).to redirect_to(activities_flow_expired_invitation_path(client_agency_id: invitation.client_agency_id))
          expect(session[:flow_id]).to be_nil
        end
      end

      context "when the invitation is manually expired" do
        before { invitation.update!(expires_at: 1.second.ago) }

        it "redirects to the CE expired-link page without creating a flow" do
          expect { get :show, params: { token: invitation.auth_token } }.not_to change(ActivityFlow, :count)

          expect(response).to redirect_to(activities_flow_expired_invitation_path(client_agency_id: invitation.client_agency_id))
          expect(session[:flow_id]).to be_nil
        end
      end

      context "when the invitation has no expiration" do
        before { invitation.update_columns(expires_at: nil) }

        it "redirects to the CE expired-link page without creating a flow" do
          expect { get :show, params: { token: invitation.auth_token } }.not_to change(ActivityFlow, :count)

          expect(response).to redirect_to(activities_flow_expired_invitation_path(client_agency_id: invitation.client_agency_id))
          expect(session[:flow_id]).to be_nil
        end
      end

      context "when a report has already been submitted for the invitation" do
        before do
          allow(Rails.application.config.client_agencies["sandbox"])
            .to receive(:allow_activity_invitation_reuse).and_return(false)
          create(:activity_flow, activity_flow_invitation: invitation, completed_at: Time.current)
        end

        it "redirects to the CE expired-link page without creating another flow" do
          expect { get :show, params: { token: invitation.auth_token } }.not_to change(ActivityFlow, :count)

          expect(response).to redirect_to(activities_flow_expired_invitation_path(client_agency_id: invitation.client_agency_id))
        end

        context "when reuse is allowed" do
          before do
            allow(Rails.application.config.client_agencies["sandbox"])
              .to receive(:allow_activity_invitation_reuse).and_return(true)
          end

          it "starts another flow from the invitation" do
            expect { get :show, params: { token: invitation.auth_token } }.to change(ActivityFlow, :count).by(1)

            expect(response).to have_http_status(:ok)
          end
        end

        context "with an older incomplete session" do
          let!(:incomplete_flow) { create(:activity_flow, activity_flow_invitation: invitation) }

          before do
            session[:flow_id] = incomplete_flow.id
            session[:flow_type] = :activity
          end

          it "redirects a separate in-progress flow to the expired-link page" do
            get :show

            expect(response).to redirect_to(activities_flow_expired_invitation_path(client_agency_id: invitation.client_agency_id))
            expect(session[:flow_id]).to eq(incomplete_flow.id)
          end
        end

        context "for Employment" do
          let(:invitation) { create(:activity_flow_invitation, employment_focused: true) }

          it "shows the same expiration page" do
            expect { get :show, params: { token: invitation.auth_token } }.not_to change(ActivityFlow, :count)

            expect(response).to redirect_to(activities_flow_expired_invitation_path(client_agency_id: invitation.client_agency_id))
          end
        end
      end

      context "when the previous flow was not submitted" do
        before { create(:activity_flow, activity_flow_invitation: invitation) }

        it "continues to allow the invitation to be used" do
          get :show, params: { token: invitation.auth_token }

          expect(response).to have_http_status(:ok)
          expect(session[:flow_type]).to eq(:activity)
        end
      end

      context "with an in-progress report in this browser" do
        let(:active_invitation) { create(:activity_flow_invitation, cbv_applicant: create(:cbv_applicant, individual_id: "member-1")) }
        let(:active) { ActivityFlow.create_from_invitation(active_invitation, SecureRandom.uuid) }

        before do
          session[:flow_type] = "activity"
          session[:flow_id] = active.id
        end

        it "warns when the same link is opened again without starting a new report" do
          expect { get :show, params: { token: active_invitation.auth_token } }.not_to change(ActivityFlow, :count)
          expect(response).to redirect_to(activities_flow_override_path(token: active_invitation.auth_token))
          expect(session[:flow_id]).to eq(active.id)
        end

        it "warns when another link is opened for the same agency member" do
          invitation.update!(cbv_applicant: create(:cbv_applicant, individual_id: "member-1"))
          get :show, params: { token: invitation.auth_token }
          expect(response).to redirect_to(activities_flow_override_path(token: invitation.auth_token))
          expect(session[:flow_id]).to eq(active.id)
        end

        it "requires confirmation even when names match but the agency member IDs differ" do
          invitation.update!(cbv_applicant: create(:cbv_applicant, individual_id: "member-2"))
          expect { get :show, params: { token: invitation.auth_token } }.not_to change(ActivityFlow, :count)
          expect(response).to redirect_to(activities_flow_override_path(token: invitation.auth_token))
          expect(session[:flow_id]).to eq(active.id)
        end

        it "keeps identical member IDs from different agencies separate" do
          invitation.update!(client_agency_id: "la_ldh", cbv_applicant: create(:cbv_applicant, :la_ldh, individual_id: "member-1"))
          get :show, params: { token: invitation.auth_token }
          expect(response).to redirect_to(activities_flow_override_path(token: invitation.auth_token))
        end

        it "starts the new report directly once the old report has been submitted" do
          active.update!(completed_at: Time.current)
          get :show, params: { token: invitation.auth_token }
          expect(response).to have_http_status(:ok)
          expect(session[:flow_id]).to eq(invitation.activity_flows.sole.id)
          expect(active.reload).to be_complete
        end
      end

      context "with agency-supplied names" do
        let(:applicant) { create(:cbv_applicant, first_name: "Lisa", last_name: "Williams") }
        let(:invitation) { create(:activity_flow_invitation, cbv_applicant: applicant) }
        let(:reporting_for_text) {
          I18n.t("activities.reporting_for.text_html", name: "#{applicant.first_name} #{applicant.last_name}")
        }

        before { get :show, params: { token: invitation.auth_token } }

        it "renders the reporting banner once with a bold name" do
          page = Capybara.string(response.body)
          expect(page).to have_text(reporting_for_text, count: 1)
          expect(page).to have_selector("strong", text: "Lisa Williams")
        end
      end

      it "creates a flow from the invitation and sets session" do
        get :show, params: { token: invitation.auth_token }

        expect(session[:flow_type]).to eq(:activity)
        expect(session[:flow_id]).to be_present
        expect(ActivityFlow.find(session[:flow_id]).activity_flow_invitation).to eq(invitation)
      end

      it "redirects to root with error for invalid token" do
        get :show, params: { token: "invalid_token" }

        expect(response).to redirect_to(root_url)
        expect(flash[:alert]).to eq(I18n.t("activities.errors.invalid_token"))
      end
    end
  end

  describe "activity hub access control" do
    it "allows access when ACTIVITY_HUB_ENABLED is true" do
      get :show, params: { client_agency_id: "sandbox" }

      expect(response).not_to redirect_to(root_url)
      expect(response).to have_http_status(:ok)
    end

    it "redirects to home when ACTIVITY_HUB_ENABLED is not set" do
      stub_environment_variable("ACTIVITY_HUB_ENABLED", nil) do
        get :show, params: { client_agency_id: "sandbox" }
      end

      expect(response).to redirect_to(root_url)
    end

    it "redirects to home when ACTIVITY_HUB_ENABLED is false" do
      stub_environment_variable("ACTIVITY_HUB_ENABLED", "false") do
        get :show, params: { client_agency_id: "sandbox" }
      end

      expect(response).to redirect_to(root_url)
    end
  end

  describe "employment focused entry page" do
    context "with a generic link" do
      it "renders the employment-focused entry without common questions" do
        get :show, params: { client_agency_id: "sandbox", employment_focused: true }

        page = Capybara.string(response.body)
        expect(page).to have_selector("h1", text: I18n.t("activities.entries.show.employment_focused.header"))
        expect(page).to have_no_selector("h2", text: I18n.t("activities.common_questions.heading"))
      end
    end

    context "when the flow is employment_focused" do
      let(:invitation) { create(:activity_flow_invitation, employment_focused: true) }

      it "renders the employment-focused entry content instead of the default content" do
        get :show, params: { token: invitation.auth_token }

        expect(response.body).to include(I18n.t("activities.entries.show.employment_focused.header"))
        expect(response.body).not_to include(I18n.t("activities.entries.show.title", benefit: "Medicaid"))
      end

      it "links to the employment activity selection screen" do
        get :show, params: { token: invitation.auth_token }

        expect(response.body).to include(activities_flow_income_add_your_work_path)
      end

      it "wires both collapsed questions to help-text tracking" do
        get :show, params: { token: invitation.auth_token }

        page = Capybara.string(response.body)
        tracking_button = 'button[aria-expanded="false"][data-controller="common-questions"][data-action="click->common-questions#view"][data-page="employment_entry"]'

        expect(page).to have_selector(
          "#{tracking_button}[data-section-identifier='what_is_emmy']",
          text: I18n.t("activities.entries.employment_focused.common_questions.what_is_emmy.title"), exact_text: true, normalize_ws: true
        )
        expect(page).to have_selector(
          "#{tracking_button}[data-section-identifier='do_i_need_to_use_emmy']",
          text: I18n.t("activities.entries.employment_focused.common_questions.do_i_need_to_use_emmy.title"), exact_text: true, normalize_ws: true
        )
      end
    end

    context "when the flow is not employment_focused" do
      let(:invitation) { create(:activity_flow_invitation, employment_focused: false) }

      it "renders the default entry content" do
        get :show, params: { token: invitation.auth_token }
        expect(response.body).to include(I18n.t("activities.entries.show.title", benefit: "Medicaid"))
        expect(response.body).not_to include(I18n.t("activities.entries.show.employment_focused.header"))
      end
    end

    context "with an existing activity session" do
      let(:flow) { create(:activity_flow, employment_focused: true) }
      let!(:employment_activity) do
        create(:employment_activity, activity_flow: flow, employer_name: "Example Employer")
      end

      before do
        session[:flow_id] = flow.id
        session[:flow_type] = :activity
      end

      it "reuses the flow without creating another flow or applicant" do
        expect {
          get :show
        }.to not_change(ActivityFlow, :count)
          .and not_change(CbvApplicant, :count)

        expect(session[:flow_id]).to eq(flow.id)
        expect(flow.reload.employment_activities).to include(employment_activity)
      end

      it "renders the employment-focused entry page" do
        get :show

        expect(response).to have_http_status(:ok)
        expect(Capybara.string(response.body)).to have_selector(
          "h1",
          text: I18n.t("activities.entries.show.employment_focused.header")
        )
      end

      context "when the session flow type is a string" do
        before { session[:flow_type] = "activity" }

        it "reuses the existing flow" do
          expect {
            get :show
          }.not_to change(ActivityFlow, :count)

          expect(session[:flow_id]).to eq(flow.id)
        end
      end
    end
  end
end
