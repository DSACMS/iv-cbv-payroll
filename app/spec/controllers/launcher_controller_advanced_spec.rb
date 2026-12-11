require "rails_helper"

RSpec::Matchers.define_negated_matcher :not_change, :change

RSpec.describe LauncherController, type: :controller do
  render_views

  describe "GET #advanced" do
    context "with the enrollment-only scenario" do
      let(:profile) { Launcher::FakeNscScenarios.by_key("enrollment_only_jordan") }
      let(:rendered) { Capybara.string(response.body) }

      before { get :advanced }

      it "lists the enrolled test user in the fake scenario options" do
        scenarios = rendered.find("#fake-test-scenarios-content", visible: :all)

        expect(scenarios).to have_field("test_scenario_enrollment_only_jordan", type: "radio", with: profile.scenario_key, visible: :all)
        expect(scenarios).to have_text(I18n.t("launcher.advanced.enrollment_only.title"))
        expect(scenarios).to have_text(I18n.t("launcher.advanced.enrollment_only.description"))
      end
    end

    context "with the mixed enrollment history scenario" do
      let(:profile) { Launcher::FakeNscScenarios.by_key("mixed_enrollment_history_harper") }
      let(:rendered) { Capybara.string(response.body) }

      before { get :advanced }

      it "lists the mixed enrollment test user in the fake scenario options" do
        scenarios = rendered.find("#fake-test-scenarios-content", visible: :all)

        expect(scenarios).to have_field("test_scenario_mixed_enrollment_history_harper", type: "radio", with: profile.scenario_key, visible: :all)
        expect(scenarios).to have_text(I18n.t("launcher.advanced.mixed_enrollment_history.title"))
        expect(scenarios).to have_text(I18n.t("launcher.advanced.mixed_enrollment_history.description"))
      end
    end

    it "offers Quinn's supplemental enrollment history in the fake scenario options" do
      get :advanced

      scenarios = Capybara.string(response.body).find("#fake-test-scenarios-content", visible: :all)
      expect(scenarios).to have_field("Quinn Testuser", type: "radio", with: "supplemental_enrollment_history_quinn", visible: :all)
    end

    context "with the mixed partial enrollment scenario" do
      let(:profile) { Launcher::FakeNscScenarios.by_key("partial_enrollment_riley") }
      let(:rendered) { Capybara.string(response.body) }

      before { get :advanced }

      it "lists the test user and describes the supplemental details flow" do
        scenarios = rendered.find("#fake-test-scenarios-content", visible: :all)

        expect(scenarios).to have_field("test_scenario_partial_enrollment_riley", type: "radio", with: profile.scenario_key, visible: :all)
        expect(scenarios).to have_text(I18n.t("launcher.advanced.mixed_partial_enrollment.title"))
        expect(scenarios).to have_text(I18n.t("launcher.advanced.mixed_partial_enrollment.description"))
      end
    end

    context "with the duplicate enrollment scenario" do
      let(:profile) { Launcher::FakeNscScenarios.by_key("duplicate_enrollments_dedupe") }
      let(:rendered) { Capybara.string(response.body) }
      let(:scenario) { rendered.find(".advanced-launcher__scenario-with-details", visible: :all) }
      let(:details) { scenario.find("details", visible: :all) }
      let(:copy_scope) { "launcher.advanced.duplicate_enrollments" }

      before { get :advanced }

      it "places Dedupe Testuser last in the fake scenario list" do
        scenarios = rendered.all("#fake-test-scenarios-content input[name=test_scenario]", visible: :all)

        expect(scenarios.last[:value]).to eq(profile.scenario_key)
        expect(scenario).to have_field("test_scenario_duplicate_enrollments_dedupe", type: "radio", with: profile.scenario_key, visible: :all)
        expect(rendered).to have_text(I18n.t("#{copy_scope}.title"))
        expect(rendered).to have_text(I18n.t("#{copy_scope}.description"))
      end

      it "lists six input records across two terms with their deduplication results" do
        rows = details.all("tbody tr", visible: :all)

        expect(rows.size).to eq(6)
        expect(details).to have_text(:all, I18n.t("#{copy_scope}.earlier_reporting_term"), count: 2)
        expect(details).to have_text(:all, I18n.t("#{copy_scope}.later_reporting_term"), count: 4)
        expect(details.find("table", visible: :all)).to have_text(:all, "(Y)", count: 3)
        expect(details).to have_text(:all, "(W)")
        expect(details).to have_text(:all, "(S)")
        expect(details).to have_text(:all, "(A)")
        expect(details).to have_text(:all, I18n.t("#{copy_scope}.remove"), count: 2)
      end

      it "provides collapsed instructions for the browser check and its limit" do
        expect(scenario).to have_selector("details:not([open]) summary", text: I18n.t("#{copy_scope}.test_data"))
        expect(details).to have_text(:all, I18n.t("#{copy_scope}.records", school_name: profile.terms.first.fetch(:school_name)))
        expect(details).to have_text(:all, I18n.t("#{copy_scope}.browser_check",
          school_name: profile.terms.first.fetch(:school_name),
          withdrawn_status: I18n.t("components.enrollment_term_table_component.status.withdrawn"),
          leave_of_absence_status: I18n.t("components.enrollment_term_table_component.status.leave_of_absence")))
        expect(details).to have_text(:all, I18n.t("#{copy_scope}.certification_check"))
      end
    end

    it "renders the show template" do
      get :advanced
      expect(response).to have_http_status(:success)
    end

    it "renders link type and sharing controls" do
      get :advanced
      rendered = Capybara.string(response.body)

      expect(rendered).to have_field("launch_type_tokenized", checked: true, visible: :all)
      expect(rendered).to have_field("launch_type_generic", visible: :all)
      expect(rendered).to have_button("Copy link")
      expect(rendered).to have_button("Open in new tab")
    end

    it "sets the session to the activity flow so the header renders Emmy branding" do
      get :advanced
      expect(session[:flow_type]).to eq(:activity)
    end

    it "displays test scenario radio options", :aggregate_failures do
      get :advanced
      rendered = response.body
      expect(rendered).to match(/Test Scenarios/i)
      expect(rendered).to include('Lynette Oyola')
      expect(rendered).to match(/Currently enrolled.*1 school/)
      expect(rendered).to include('Rick Banas')
      expect(rendered).to match(/Enrolled half-time.*2 schools/)
      expect(rendered).to include('Dominique Ricardo')
      expect(rendered).to include('Not currently enrolled')
      expect(rendered).to include('Linda Cooper')
      expect(rendered).to include('No NSC record found')
      expect(rendered).to include('Sam Testuser')
      expect(rendered).to include('Ziggy Testuser')
    end

    it "displays fake test scenario options with single and multi-term" do
      get :advanced
      rendered = response.body
      expect(rendered).to include('Fake Test Scenarios')
      expect(rendered).to include('id="test_scenario_partial_enrollment_multi_term"')
      expect(rendered).to include('id="test_scenario_partial_enrollment_taylor"')
      expect(rendered).to include('id="test_scenario_renewal_half_time_last_4_of_6_avery"')
      expect(rendered).to include('id="test_scenario_partial_enrollment_maya"')
      expect(rendered).to include('id="test_scenario_summer_term_carryover_sage"')
      expect(rendered).to include('id="test_scenario_spring_fall_no_summer_morgan"')
      expect(rendered).to include('Avery Testuser')
      expect(rendered).to include('Sage Testuser')
      expect(rendered).to include('Morgan Testuser')
      expect(rendered).to include('Spring carryover for summer months')
      expect(rendered).to include('Spring and fall enrollment with no summer term')
    end
  end

  describe "POST #create" do
    context "with the duplicate enrollment scenario" do
      let(:profile) { Launcher::FakeNscScenarios.by_key("duplicate_enrollments_dedupe") }

      it "creates an invitation for the fake NSC identity" do
        post :create, params: {
          client_agency_id: "sandbox", launch_type: "tokenized", test_scenario: profile.scenario_key
        }, format: :json

        expect(ActivityFlowInvitation.last.cbv_applicant).to have_attributes(
          first_name: profile.first_name, last_name: profile.last_name, date_of_birth: profile.date_of_birth
        )
      end
    end

    context "with a generic launch" do
      it "redirects to the generic activities link" do
        post :create, params: {
          client_agency_id: "sandbox",
          launch_type: "generic",
          reporting_window: "application"
        }

        expect(response).to redirect_to("/activities/links/sandbox?reporting_window=application")
      end

      it "includes override params in the URL" do
        post :create, params: {
          client_agency_id: "sandbox",
          launch_type: "generic",
          reporting_window: "renewal",
          reporting_window_months: "6",
          renewal_required_months: "2",
          launcher_timeout: "10"
        }
        location = response.location
        expect(location).to include("reporting_window=renewal")
        expect(location).to include("reporting_window_months=6")
        expect(location).to include("renewal_required_months=2")
        expect(location).to include("launcher_timeout=10")
      end

      it "includes reporting_window_start param in the URL" do
        post :create, params: {
          client_agency_id: "sandbox",
          launch_type: "generic",
          reporting_window: "application",
          reporting_window_start: "2024-10-01"
        }
        expect(response.location).to include("reporting_window_start=2024-10-01")
      end

      it "filters out blank override params" do
        post :create, params: {
          client_agency_id: "sandbox",
          launch_type: "generic",
          reporting_window: "application",
          reporting_window_months: "",
          renewal_required_months: "",
          launcher_timeout: ""
        }
        location = response.location
        expect(location).not_to include("reporting_window_months")
        expect(location).not_to include("renewal_required_months")
        expect(location).not_to include("launcher_timeout")
      end

      it "includes renewal_required_months for application reporting windows too" do
        post :create, params: {
          client_agency_id: "sandbox",
          launch_type: "generic",
          reporting_window: "application",
          reporting_window_months: "12",
          renewal_required_months: "1"
        }

        expect(response.location).to include("renewal_required_months=1")
      end

      it "returns the generated URL as JSON" do
        post :create, params: {
          client_agency_id: "sandbox",
          launch_type: "generic",
          reporting_window: "application"
        }, format: :json

        parsed_response = JSON.parse(response.body)

        expect(response).to have_http_status(:success)
        expect(parsed_response.fetch("url")).to include("/activities/links/sandbox")
      end
    end

    context "with a tokenized launch" do
      it "creates an ActivityFlowInvitation and redirects to its URL" do
        expect {
          post :create, params: {
            client_agency_id: "sandbox",
            launch_type: "tokenized",
            reporting_window: "application"
          }
        }.to change(ActivityFlowInvitation, :count).by(1)

        invitation = ActivityFlowInvitation.last
        expect(invitation.client_agency_id).to eq("sandbox")
        expect(invitation.reference_id).to start_with("demo-")
        expect(response).to redirect_to(%r{/activities/start/#{invitation.auth_token}})
      end

      it "includes override params in the URL" do
        post :create, params: {
          client_agency_id: "sandbox",
          launch_type: "tokenized",
          reporting_window: "renewal",
          renewal_required_months: "3",
          launcher_timeout: "15"
        }
        location = response.location
        expect(location).to include("reporting_window=renewal")
        expect(location).to include("renewal_required_months=3")
        expect(location).to include("launcher_timeout=15")
      end

      it "returns the generated URL as JSON" do
        expect {
          post :create, params: {
            client_agency_id: "sandbox",
            launch_type: "tokenized",
            reporting_window: "application"
          }, format: :json
        }.to change(ActivityFlowInvitation, :count).by(1)

        invitation = ActivityFlowInvitation.last
        parsed_response = JSON.parse(response.body)

        expect(response).to have_http_status(:success)
        expect(parsed_response).to include("url")
        expect(parsed_response.fetch("url")).to include("/activities/start/#{invitation.auth_token}?reporting_window=application")
      end
    end

    context "with CBV flow type" do
      context "with a generic launch" do
        it "redirects to the CBV generic link" do
          post :create, params: {
            flow_type: "cbv",
            client_agency_id: "sandbox",
            launch_type: "generic"
          }

          expect(response).to redirect_to("/cbv/links/sandbox")
        end

        it "includes override params in the URL" do
          post :create, params: {
            flow_type: "cbv",
            client_agency_id: "sandbox",
            launch_type: "generic",
            launcher_timeout: "10"
          }
          location = response.location
          expect(location).to include("launcher_timeout=10")
        end

        it "filters out reporting_window params" do
          post :create, params: {
            flow_type: "cbv",
            client_agency_id: "sandbox",
            launch_type: "generic",
            reporting_window: "application",
            reporting_window_months: "6",
            renewal_required_months: "3",
            reporting_window_start: "2024-10-01",
            launcher_timeout: "10"
          }
          location = response.location
          expect(location).not_to include("reporting_window")
          expect(location).not_to include("reporting_window_months")
          expect(location).not_to include("renewal_required_months")
          expect(location).not_to include("reporting_window_start")
          expect(location).to include("launcher_timeout=10")
        end

        it "returns the generated CBV generic URL as JSON" do
          post :create, params: {
            flow_type: "cbv",
            client_agency_id: "sandbox",
            launch_type: "generic",
            launcher_timeout: "10"
          }, format: :json

          parsed_response = JSON.parse(response.body)
          expect(response).to have_http_status(:success)
          expect(parsed_response.fetch("url")).to include("/cbv/links/sandbox")
          expect(parsed_response.fetch("url")).to include("launcher_timeout=10")
        end
      end

      context "with a tokenized launch" do
        it "creates a CbvFlowInvitation and redirects to its URL" do
          expect {
            post :create, params: {
              flow_type: "cbv",
              client_agency_id: "sandbox",
              launch_type: "tokenized"
            }
          }.to change(CbvFlowInvitation, :count).by(1)

          invitation = CbvFlowInvitation.last
          expect(invitation.client_agency_id).to eq("sandbox")
          expect(response).to redirect_to(%r{/start/#{invitation.auth_token}})
        end

        it "includes client_agency_id in the redirect URL" do
          post :create, params: {
            flow_type: "cbv",
            client_agency_id: "nh_dhhs",
            launch_type: "tokenized"
          }
          location = response.location
          expect(location).to include("client_agency_id=nh_dhhs")
        end

        it "uses the request host in the redirect URL" do
          post :create, params: {
            flow_type: "cbv",
            client_agency_id: "sandbox",
            launch_type: "tokenized"
          }
          location = response.location
          expect(location).to start_with("http://test.host")
        end

        it "includes override params in the URL" do
          post :create, params: {
            flow_type: "cbv",
            client_agency_id: "sandbox",
            launch_type: "tokenized",
            launcher_timeout: "15"
          }
          location = response.location
          expect(location).to include("launcher_timeout=15")
        end

        it "filters out reporting_window params" do
          post :create, params: {
            flow_type: "cbv",
            client_agency_id: "sandbox",
            launch_type: "tokenized",
            reporting_window: "renewal",
            reporting_window_months: "3",
            renewal_required_months: "2",
            reporting_window_start: "2024-10-01",
            launcher_timeout: "15"
          }
          location = response.location
          expect(location).not_to include("reporting_window")
          expect(location).not_to include("reporting_window_months")
          expect(location).not_to include("renewal_required_months")
          expect(location).not_to include("reporting_window_start")
          expect(location).to include("launcher_timeout=15")
        end

        it "creates a User and CbvApplicant" do
          expect {
            post :create, params: {
              flow_type: "cbv",
              client_agency_id: "sandbox",
              launch_type: "tokenized"
            }
          }.to change(User, :count).by(1)
            .and change(CbvApplicant, :count).by(1)

          user = User.last
          expect(user.email).to eq("launcher+sandbox@navapbc.com")
          expect(user.is_service_account).to be true

          applicant = CbvApplicant.last
          expect(applicant.first_name).to eq("Sample")
          expect(applicant.last_name).to eq("User")
        end

        it "returns the generated CBV URL as JSON" do
          expect {
            post :create, params: {
              flow_type: "cbv",
              client_agency_id: "sandbox",
              launch_type: "tokenized",
              launcher_timeout: "15"
            }, format: :json
          }.to change(CbvFlowInvitation, :count).by(1)

          invitation = CbvFlowInvitation.last
          parsed_response = JSON.parse(response.body)

          expect(response).to have_http_status(:success)
          expect(parsed_response.fetch("url")).to include("/start/#{invitation.auth_token}")
          expect(parsed_response.fetch("url")).to include("launcher_timeout=15")
        end
      end
    end

    context "behind a reverse proxy (ngrok)" do
      it "does not include the local server port in redirect URLs" do
        request.headers["X-Forwarded-Proto"] = "https"
        request.headers["Host"] = "abc123.ngrok-free.app"
        post :create, params: {
          client_agency_id: "sandbox",
          launch_type: "generic",
          reporting_window: "application"
        }
        expect(response.location).to start_with("https://abc123.ngrok-free.app/")
        expect(response.location).not_to include(":3000")
      end
    end

    context "with an NSC test scenario" do
      shared_examples "creates CbvApplicant with correct data" do |scenario_key, first_name, last_name, dob|
        it "creates a CbvApplicant with #{first_name}'s data" do
          expect {
            post :create, params: {
              client_agency_id: "sandbox",
              test_scenario: scenario_key,
              reporting_window: "application"
            }
          }.to change(CbvApplicant, :count).by(1)

          applicant = CbvApplicant.last
          expect(applicant.first_name).to eq(first_name)
          expect(applicant.last_name).to eq(last_name)
          expect(applicant.date_of_birth).to eq(Date.parse(dob))
        end
      end

      it_behaves_like "creates CbvApplicant with correct data", "lynette", "Lynette", "Oyola", "1988-10-24"
      it_behaves_like "creates CbvApplicant with correct data", "rick", "Rick", "Banas", "1979-08-18"
      it_behaves_like "creates CbvApplicant with correct data", "dominique", "Dominique", "Ricardo", "1978-01-12"
      it_behaves_like "creates CbvApplicant with correct data", "linda", "Linda", "Cooper", "1999-01-01"

      it "creates an ActivityFlowInvitation and redirects to its URL" do
        expect {
          post :create, params: {
            client_agency_id: "sandbox",
            test_scenario: "lynette",
            reporting_window: "renewal"
          }
        }.to change(ActivityFlowInvitation, :count).by(1)

        invitation = ActivityFlowInvitation.last
        expect(invitation.client_agency_id).to eq("sandbox")
        expect(invitation.reference_id).to eq("demo-lynette")
        expect(invitation.cbv_applicant).to be_present
        expect(response).to redirect_to(%r{/activities/start/#{invitation.auth_token}})
      end

      it "includes all override params including reporting_window_start" do
        post :create, params: {
          client_agency_id: "sandbox",
          test_scenario: "rick",
          reporting_window: "renewal",
          renewal_required_months: "2",
          reporting_window_start: "10/01/2024",
          launcher_timeout: "20"
        }
        location = response.location
        expect(location).to include("reporting_window=renewal")
        expect(location).to include("renewal_required_months=2")
        expect(location).to include("reporting_window_start=2024-10-01")
        expect(location).to include("launcher_timeout=20")
      end

      it "raises an error for an unknown test scenario" do
        expect {
          post :create, params: {
            client_agency_id: "sandbox",
            test_scenario: "nonexistent"
          }
        }.to raise_error(ArgumentError, "Unknown test scenario: nonexistent")
      end
    end

    context "with a fake test scenario" do
      it "creates a tokenized invitation and redirects to /activities/start" do
        expect {
          post :create, params: {
            client_agency_id: "sandbox",
            test_scenario: "partial_enrollment_sam"
          }
        }.to change(ActivityFlowInvitation, :count).by(1)
          .and not_change(ActivityFlow, :count)
          .and not_change(EducationActivity, :count)
          .and not_change(NscEnrollmentTerm, :count)

        invitation = ActivityFlowInvitation.last
        expect(invitation.reference_id).to eq("demo-partial_enrollment_sam")
        expect(response).to redirect_to(%r{/activities/start/#{invitation.auth_token}})
      end

      it "creates a CbvApplicant with Sam's data" do
        expect {
          post :create, params: {
            client_agency_id: "sandbox",
            test_scenario: "partial_enrollment_sam"
          }
        }.to change(CbvApplicant, :count).by(1)

        applicant = CbvApplicant.last
        expect(applicant.first_name).to eq("Sam")
        expect(applicant.last_name).to eq("Testuser")
        expect(applicant.date_of_birth).to eq(Date.parse("1990-05-15"))
      end

      it "supports launching Ziggy fake test scenario" do
        expect {
          post :create, params: {
            client_agency_id: "sandbox",
            test_scenario: "partial_enrollment_ziggy"
          }
        }.to change(ActivityFlowInvitation, :count).by(1)
          .and not_change(ActivityFlow, :count)
          .and not_change(EducationActivity, :count)
          .and not_change(NscEnrollmentTerm, :count)

        invitation = ActivityFlowInvitation.last
        expect(invitation.reference_id).to eq("demo-partial_enrollment_ziggy")
        expect(response).to redirect_to(%r{/activities/start/#{invitation.auth_token}})
      end

      it "supports launching Casey fake test user with mixed enrollment statuses" do
        expect {
          post :create, params: {
            client_agency_id: "sandbox",
            test_scenario: "partial_enrollment_casey"
          }
        }.to change(ActivityFlowInvitation, :count).by(1)
          .and not_change(ActivityFlow, :count)
          .and not_change(EducationActivity, :count)
          .and not_change(NscEnrollmentTerm, :count)

        invitation = ActivityFlowInvitation.last
        expect(invitation.reference_id).to eq("demo-partial_enrollment_casey")
        expect(response).to redirect_to(%r{/activities/start/#{invitation.auth_token}})
      end

      it "supports launching Taylor fake test user with partial half-time coverage" do
        expect {
          post :create, params: {
            client_agency_id: "sandbox",
            test_scenario: "partial_enrollment_taylor"
          }
        }.to change(ActivityFlowInvitation, :count).by(1)
          .and not_change(ActivityFlow, :count)
          .and not_change(EducationActivity, :count)
          .and not_change(NscEnrollmentTerm, :count)

        invitation = ActivityFlowInvitation.last
        expect(invitation.reference_id).to eq("demo-partial_enrollment_taylor")
        expect(response).to redirect_to(%r{/activities/start/#{invitation.auth_token}})
      end

      it "supports launching Avery fake test user with four months of half-time coverage" do
        expect {
          post :create, params: {
            client_agency_id: "sandbox",
            test_scenario: "renewal_half_time_last_4_of_6_avery"
          }
        }.to change(ActivityFlowInvitation, :count).by(1)
          .and not_change(ActivityFlow, :count)
          .and not_change(EducationActivity, :count)
          .and not_change(NscEnrollmentTerm, :count)

        invitation = ActivityFlowInvitation.last
        expect(invitation.reference_id).to eq("demo-renewal_half_time_last_4_of_6_avery")
        expect(response).to redirect_to(%r{/activities/start/#{invitation.auth_token}})
      end

      it "supports launching Maya fake test user with multiple enrollments at the same school" do
        expect {
          post :create, params: {
            client_agency_id: "sandbox",
            test_scenario: "partial_enrollment_maya"
          }
        }.to change(ActivityFlowInvitation, :count).by(1)
          .and not_change(ActivityFlow, :count)
          .and not_change(EducationActivity, :count)
          .and not_change(NscEnrollmentTerm, :count)

        invitation = ActivityFlowInvitation.last
        expect(invitation.reference_id).to eq("demo-partial_enrollment_maya")
        expect(response).to redirect_to(%r{/activities/start/#{invitation.auth_token}})
      end

      it "supports launching the summer carryover fake test user" do
        expect {
          post :create, params: {
            client_agency_id: "sandbox",
            test_scenario: "summer_term_carryover_sage",
            reporting_window_start: "07/01/2025"
          }
        }.to change(ActivityFlowInvitation, :count).by(1)
          .and not_change(ActivityFlow, :count)
          .and not_change(EducationActivity, :count)
          .and not_change(NscEnrollmentTerm, :count)

        invitation = ActivityFlowInvitation.last
        expect(invitation.reference_id).to eq("demo-summer_term_carryover_sage")
        expect(response).to redirect_to(%r{/activities/start/#{invitation.auth_token}})
        expect(response.location).to include("reporting_window_start=2025-07-01")
      end

      it "supports launching the spring and fall no-summer fake test user" do
        expect {
          post :create, params: {
            client_agency_id: "sandbox",
            test_scenario: "spring_fall_no_summer_morgan",
            reporting_window_start: "06/01/2025"
          }
        }.to change(ActivityFlowInvitation, :count).by(1)
          .and not_change(ActivityFlow, :count)
          .and not_change(EducationActivity, :count)
          .and not_change(NscEnrollmentTerm, :count)

        invitation = ActivityFlowInvitation.last
        expect(invitation.reference_id).to eq("demo-spring_fall_no_summer_morgan")
        expect(response).to redirect_to(%r{/activities/start/#{invitation.auth_token}})
        expect(response.location).to include("reporting_window_start=2025-06-01")
      end
    end

    context "with a multi-term fake test scenario" do
      it "creates a tokenized invitation and redirects to /activities/start" do
        expect {
          post :create, params: {
            client_agency_id: "sandbox",
            test_scenario: "partial_enrollment_multi_term"
          }
        }.to change(ActivityFlowInvitation, :count).by(1)
          .and not_change(ActivityFlow, :count)
          .and not_change(EducationActivity, :count)
          .and not_change(NscEnrollmentTerm, :count)

        invitation = ActivityFlowInvitation.last
        expect(invitation.reference_id).to eq("demo-partial_enrollment_multi_term")
        expect(response).to redirect_to(%r{/activities/start/#{invitation.auth_token}})
      end

      it "does not force reporting window months on the server" do
        post :create, params: {
          client_agency_id: "sandbox",
          test_scenario: "partial_enrollment_multi_term"
        }

        expect(response.location).not_to include("reporting_window_months")
      end

      it "passes through manually selected reporting window months" do
        post :create, params: {
          client_agency_id: "sandbox",
          test_scenario: "partial_enrollment_multi_term",
          reporting_window_months: "2"
        }

        expect(response.location).to include("reporting_window_months=2")
      end
    end
  end

  context "with activity flow, tokenized launch type, and employment_focused" do
    it "persists employment_focused on the created invitation and excludes it from the url" do
      post :create, params: {
        flow_type: "activity",
        client_agency_id: "sandbox",
        launch_type: "tokenized",
        reporting_window: "application",
        reporting_window_months: "2",
        employment_focused: "true"
      }, format: :json

      expect(response).to have_http_status(:success)
      json = JSON.parse(response.body)
      expect(json["url"]).to be_present
      expect(json["url"]).not_to include("employment_focused")
      expect(ActivityFlowInvitation.last.employment_focused).to be(true)
    end

    it "defaults employment_focused to false when not provided" do
      post :create, params: {
        flow_type: "activity",
        client_agency_id: "sandbox",
        launch_type: "tokenized",
        reporting_window: "application",
        reporting_window_months: "2"
      }, format: :json

      expect(response).to have_http_status(:success)
      expect(ActivityFlowInvitation.last.employment_focused).to be(false)
    end
  end

  context "with a CE flow variant radio selection" do
    let(:variant) { "standard" }
    let(:launch_params) do
      { flow_type: "activity", client_agency_id: "sandbox", launch_type: "tokenized", ce_flow_variant: variant }
    end

    it "creates standard CE without either flag" do
      post :create, params: launch_params, format: :json

      expect(response).to be_successful
      expect(ActivityFlowInvitation.last).to have_attributes(employment_focused: false, unpaid_work_only: false)
    end

    context "with Employment-focused selected" do
      let(:variant) { "employment_focused" }

      it "sets only the Employment-focused flag" do
        post :create, params: launch_params, format: :json

        expect(response).to be_successful
        expect(ActivityFlowInvitation.last).to have_attributes(employment_focused: true, unpaid_work_only: false)
      end
    end

    context "with unpaid work selected" do
      let(:variant) { "unpaid_work_only" }

      it "sets only the unpaid-work-only flag" do
        post :create, params: launch_params, format: :json

        expect(response).to be_successful
        expect(ActivityFlowInvitation.last).to have_attributes(employment_focused: false, unpaid_work_only: true)
      end
    end

    context "with multiple selections" do
      let(:variant) { %w[standard employment_focused] }

      it "rejects the request with the single-option error" do
        post :create, params: launch_params, format: :json

        expect(response).to have_http_status(:unprocessable_content)
        expect(JSON.parse(response.body)).to eq("error" => I18n.t("launcher.advanced.invalid_ce_flow_variant"))
      end
    end

    context "with an invalid selection" do
      let(:variant) { "invalid" }

      it "rejects the request before creating an invitation" do
        expect { post :create, params: launch_params, format: :json }.not_to change(ActivityFlowInvitation, :count)
        expect(response).to have_http_status(:unprocessable_content)
        expect(JSON.parse(response.body)).to eq("error" => I18n.t("launcher.advanced.invalid_ce_flow_variant"))
      end
    end
  end

  context "when flow_type is omitted" do
    let(:launch_params) { { client_agency_id: "sandbox", launch_type: "tokenized" } }

    context "with conflicting legacy flags" do
      let(:launch_params) { super().merge(employment_focused: "true", unpaid_work_only: "true") }

      it "rejects the request before creating an activity invitation" do
        expect { post :create, params: launch_params, format: :json }.not_to change(ActivityFlowInvitation, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(JSON.parse(response.body)).to eq("error" => I18n.t("launcher.advanced.invalid_ce_flow_variant"))
      end
    end

    context "with an invalid CE flow variant" do
      let(:launch_params) { super().merge(ce_flow_variant: "invalid") }

      it "rejects the request before creating an activity invitation" do
        expect { post :create, params: launch_params, format: :json }.not_to change(ActivityFlowInvitation, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(JSON.parse(response.body)).to eq("error" => I18n.t("launcher.advanced.invalid_ce_flow_variant"))
      end
    end
  end

  context "with incompatible activity flow options" do
    let(:launch_params) do
      { flow_type: "activity", client_agency_id: "sandbox", launch_type: "tokenized",
        employment_focused: "true", unpaid_work_only: "true" }
    end

    it "rejects JSON requests before creating an invitation" do
      expect { post :create, params: launch_params, format: :json }.not_to change(ActivityFlowInvitation, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(JSON.parse(response.body)).to eq("error" => I18n.t("launcher.advanced.invalid_ce_flow_variant"))
    end

    it "rejects nested launcher parameters" do
      post :create, params: { launcher: launch_params }, format: :json

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "redirects HTML requests with an explanation" do
      post :create, params: launch_params

      expect(response).to redirect_to("/launcher/advanced")
      expect(flash[:alert]).to eq(I18n.t("launcher.advanced.invalid_ce_flow_variant"))
    end

    context "when Employment-focused is explicitly false" do
      let(:launch_params) { super().merge(employment_focused: "false") }

      it "allows unpaid-work-only invitations" do
        post :create, params: launch_params, format: :json

        expect(response).to be_successful
        expect(ActivityFlowInvitation.last).to have_attributes(employment_focused: false, unpaid_work_only: true)
      end
    end
  end
end
