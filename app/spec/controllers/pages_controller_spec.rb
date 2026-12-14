require "rails_helper"

RSpec.describe PagesController do
  render_views

  describe "agency partnership heading" do
    let(:host) { "example.gov" }
    let(:development) { false }
    let(:rendered) { Capybara.string(response.body) }

    before do
      request.host = host
      allow(Rails.env).to receive(:development?).and_return(development)
      allow(controller).to receive_messages(
        client_agency_from_domain: nil,
        current_agency: Rails.application.config.client_agencies["sandbox"]
      )
      get :home
    end

    it "shows only the government banner on a government host" do
      expect(rendered).to have_button(I18n.t("application.government_banner.how_you_know"))
      expect(rendered).to have_no_text(I18n.t("shared.header.preheader.default"))
    end

    context "in local development" do
      let(:host) { "localhost" }
      let(:development) { true }

      it "shows only the government banner" do
        expect(rendered).to have_button(I18n.t("application.government_banner.how_you_know"))
        expect(rendered).to have_no_text(I18n.t("shared.header.preheader.default"))
      end
    end

    context "on a non-government host" do
      let(:host) { "example.org" }

      it "shows only the partnership heading" do
        expect(rendered).to have_text(I18n.t("shared.header.preheader.default"))
        expect(rendered).to have_no_selector("section.usa-banner")
      end
    end

    context "with gov in a subdomain" do
      let(:host) { "example.gov.com" }

      it "shows only the partnership heading" do
        expect(rendered).to have_text(I18n.t("shared.header.preheader.default"))
        expect(rendered).to have_no_selector("section.usa-banner")
      end
    end
  end

  describe "government banner" do
    let(:rendered) { Capybara.string(response.body) }

    before do
      request.host = "example.gov"
    end

    it "renders the banner in the application layout" do
      get :home

      expect(rendered).to have_selector("section.usa-banner", count: 1)
      expect(rendered).to have_button(I18n.t("application.government_banner.how_you_know"))
      expect(rendered).to have_text(I18n.t("application.government_banner.gov_heading"))
    end

    context "on a non-government host" do
      before { request.host = "example.org" }

      it "omits the banner" do
        get :home

        expect(rendered).to have_no_selector("section.usa-banner")
      end
    end
  end

  describe "#home" do
    it "renders" do
      get :home
      expect(response).to be_successful
      expect(response.body).to have_text(I18n.t("pages.home.header"))
    end

    context "when on an agency subdomain with an active pilot" do
      before do
        stub_client_agency_config_value("la_ldh", "agency_domain", "la.reportmyincome.org")
        stub_client_agency_config_value("la_ldh", "pilot_ended", false)
      end

      it "redirects to the client agency entries page when the hostname matches a client agency domain" do
        request.host = "la.reportmyincome.org"
        get :home
        expect(response).to redirect_to(cbv_flow_new_path(client_agency_id: "la_ldh"))
      end

      it "defaults to sms origin for LA when no origin provided" do
        request.host = "la.reportmyincome.org"
        get :home
        expect(session[:cbv_origin]).to eq("sms")
      end

      it "uses provided origin parameter when given" do
        request.host = "la.reportmyincome.org"
        get :home, params: { origin: "mail" }
        expect(session[:cbv_origin]).to eq("mail")
      end
    end

    context "when on an agency subdomain with an ended pilot" do
      before do
        stub_client_agency_config_value("la_ldh", "agency_domain", "la.reportmyincome.org")
        stub_client_agency_config_value("la_ldh", "pilot_ended", true)
      end

      it "renders the pilot end page" do
        request.host = "la.reportmyincome.org"
        get :home
        expect(response).to render_template("pages/_la_ldh_pilot_end")
      end
    end

    context "when agency has generic links disabled" do
      before do
        stub_client_agency_config_value("sandbox", "agency_domain", "sandbox.reportmyincome.org")
        stub_client_agency_config_value("sandbox", "pilot_ended", false)
        stub_client_agency_config_value("sandbox", "generic_links_disabled", true)
      end

      it "does not redirect to generic links" do
        request.host = "sandbox.reportmyincome.org"
        get :home
        expect(response).not_to redirect_to(cbv_flow_new_path(client_agency_id: "sandbox"))
        expect(response).to have_http_status(:ok)
      end
    end

    context "when cbv_flow_timeout param is present" do
      before do
        stub_client_agency_config_value("sandbox", "agency_domain", "sandbox.reportmyincome.org")
        stub_client_agency_config_value("sandbox", "pilot_ended", false)
        request.host = "sandbox.reportmyincome.org"
        get :home, params: { cbv_flow_timeout: true }
      end

      it "does not redirect to new flow path" do
        expect(response).not_to redirect_to(cbv_flow_new_path(client_agency_id: "sandbox"))
        expect(response).to have_http_status(:ok)
      end

      it "renders the session timeout flash message" do
        expect(response.body).to include(I18n.t("cbv.error_missing_token_html").gsub("\n", " "))
      end
    end

    context "when an activity flow timeout is present" do
      before do
        stub_client_agency_config_value("sandbox", "agency_domain", "sandbox.reportmyincome.org")
        stub_client_agency_config_value("sandbox", "pilot_ended", false)
        request.host = "sandbox.reportmyincome.org"
        get :home, params: {
          activity_flow_timeout: true,
          client_agency_id: "sandbox"
        }
      end

      it "renders the activity flow timeout page" do
        expect(response).to render_template("pages/activity_flow_timeout")
        expect(response.body).to have_selector(
          "h1",
          text: I18n.t("pages.activity_flow_timeout.header")
        )
        expect(response.body).to have_text(
          I18n.t("pages.activity_flow_timeout.description", agency_acronym: I18n.t("shared.agency_acronym.sandbox"))
        )
        expect(response.body).to have_selector(
          ".usa-summary-box",
          text: I18n.t("pages.activity_flow_timeout.summary_box.header")
        )
      end

      it "renders the agency contact options" do
        expect(response.body).to have_text(
          I18n.t("pages.activity_flow_timeout.issues")
        )
      end
    end

    context "when an activity flow timeout has no agency" do
      before do
        get :home, params: { activity_flow_timeout: true }
      end

      it "refers to the state's website" do
        expect(response.body).to have_text(
          I18n.t("pages.activity_flow_timeout.description", agency_acronym: I18n.t("pages.activity_flow_timeout.agency_fallback"))
        )
      end
    end

    context "when tracking timeout page views" do
      before do
        stub_client_agency_config_value("sandbox", "agency_domain", "sandbox.reportmyincome.org")
        stub_client_agency_config_value("sandbox", "pilot_ended", false)
        request.host = "sandbox.reportmyincome.org"
      end

      it "tracks activity-flow timeout page views" do
        expect(EventTrackingJob).to receive(:perform_later).with(
          TrackEvent::ActivityTimeoutPageViewed,
          anything,
          hash_including(client_agency_id: "sandbox")
        )

        get :home, params: { activity_flow_timeout: true, client_agency_id: "sandbox" }
      end

      it "does not track CBV timeout pages as activity-flow timeout views" do
        expect(EventTrackingJob).not_to receive(:perform_later).with(
          TrackEvent::ActivityTimeoutPageViewed,
          anything,
          anything
        )

        get :home, params: { cbv_flow_timeout: true }
      end
    end
  end

  describe "#error_404" do
    it "renders with a link to the homepage" do
      get :error_404
      expect(response.status).to eq(404)
      expect(response.body).to include("We can&#39;t find the page")
      expect(response.body).to include("Return to welcome")
    end

    describe "when a cbv_flow_id is in the session" do
      let(:cbv_flow) { create(:cbv_flow, :invited) }

      it "renders with a link to restart that CBV flow" do
        get :error_404, session: { flow_id: cbv_flow.id }
        expect(response.status).to eq(404)
        expect(response.body).to include("Return to entry page")
      end
    end

    describe "when on an agency subdomain" do
      let(:cbv_flow) { create(:cbv_flow, :invited) }

      it "renders" do
        request.host = "la.reportmyincome.org"
        get :error_404, session: { flow_id: cbv_flow.id }
        expect(response.status).to eq(404)
        expect(response.body).to include("Return to entry page")
      end
    end
  end

  describe "#error_500" do
    it "renders" do
      get :error_500
      expect(response.status).to eq(500)
      expect(response.body).to include("It looks like something went wrong")
    end

    describe "when on an agency subdomain" do
      let(:cbv_flow) { create(:cbv_flow, :invited) }

      it "renders" do
        request.host = "la.reportmyincome.org"
        get :error_500, session: { flow_id: cbv_flow.id }
        expect(response.status).to eq(500)
        expect(response.body).to include("It looks like something went wrong")
      end
    end
  end
end
