require "rails_helper"

RSpec.describe Activities::DocumentUploadsController, type: :controller do
  include_context "activity_hub"

  render_views

  let(:employment_focused) { false }
  let(:unpaid_work_only) { false }
  let(:activity_flow) do
    create(
      :activity_flow,
      volunteering_activities_count: 0,
      work_program_activities_count: 0,
      education_activities_count: 0,
      reporting_window_months: 1,
      employment_focused: employment_focused,
      unpaid_work_only: unpaid_work_only
    )
  end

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

  describe "empty upload confirmation" do
    let(:activity) { create(:work_program_activity, activity_flow: activity_flow) }
    let(:rendered) { Capybara.string(response.body) }

    context "in a tokenized flow" do
      before do
        activity_flow.update!(activity_flow_invitation: create(:activity_flow_invitation))
        get :new, params: { work_program_id: activity.id }
      end

      it "renders a confirmation dialog whose submit button belongs to the upload form" do
        expect(rendered).to have_selector("#empty-document-upload-modal", visible: :all,
          text: I18n.t("activities.document_uploads.new.empty_confirmation.heading"))
        expect(rendered).to have_selector("button[type='submit'][form='document-upload-form'][data-confirm-without-upload='true']", visible: :all)
      end
    end

    context "in a generic flow" do
      before { get :new, params: { work_program_id: activity.id } }

      it "does not add the confirmation modal" do
        expect(rendered).to have_no_selector("#empty-document-upload-modal", visible: :all)
        expect(rendered).to have_no_selector("[data-document-upload-target='emptyUploadTrigger']", visible: :all)
      end
    end
  end

  describe "work program tracking" do
    let(:activity) { create(:work_program_activity, activity_flow: activity_flow) }

    before { allow(controller).to receive(:track_event).and_call_original }

    it "tracks the upload view and enables shared navigation tracking" do
      get :new, params: { work_program_id: activity.id }

      expect(controller).to have_received(:track_event).with(TrackEvent::WorkProgramDocumentUploadViewed, work_program_activity_id: activity.id)
      expect(Capybara.string(response.body)).to have_selector('[data-activity-flow-header-track-event-prefix-value="WorkProgram"]')
    end

    it "tracks continuing without attachments" do
      post :create, params: { work_program_id: activity.id }

      expect(controller).to have_received(:track_event).with(TrackEvent::WorkProgramDocumentUploadSubmitted,
        work_program_activity_id: activity.id, document_count: 0)
    end

    it "tracks successful uploads without sending file contents or names" do
      post :create, params: { work_program_id: activity.id,
        activity: { document_uploads: [ fixture_file_upload("document_upload.pdf", "application/pdf") ] } }

      expect(controller).to have_received(:track_event).with(TrackEvent::WorkProgramDocumentUploadSubmitted,
        work_program_activity_id: activity.id, document_count: 1)
    end

    it "tracks upload validation errors without counting a successful submission" do
      allow(controller).to receive(:set_activity) { controller.instance_variable_set(:@activity, activity) }
      allow(activity).to receive(:update) do
        activity.errors.add(:document_uploads, :invalid)
        false
      end

      post :create, params: { work_program_id: activity.id, activity: { document_uploads: [ fixture_file_upload("document_upload.pdf", "application/pdf") ] } }

      expect(controller).to have_received(:track_event).once.with(TrackEvent::WorkProgramDocumentUploadValidationFailed,
        work_program_activity_id: activity.id, error_fields: %w[document_uploads])
    end
  end

  describe "flow-specific upload copy" do
    let(:activity) { create(:employment_activity, activity_flow: activity_flow, compensation_type: compensation_type) }
    let(:compensation_type) { :paid }
    let(:rendered) { Capybara.string(response.body) }
    let(:upload_params) { { employment_id: activity.id } }

    before { get :new, params: upload_params }

    it "keeps the original title for standard CE" do
      expect(rendered).to have_selector("h1", text: I18n.t("activities.document_uploads.new.title", name: activity.employer_name), exact_text: true)
    end

    it "keeps the document suggestions in an accordion for standard CE" do
      expect(rendered).to have_button(I18n.t("activities.document_uploads.new.suggestion_title"))
      expect(rendered).to have_no_selector("#document-upload-suggestions-heading")
      expect(rendered).to have_no_selector("#document-upload-reason")
    end

    context "with unpaid work in standard CE" do
      let(:compensation_type) { :unpaid_or_in_kind }

      it "keeps the original title" do
        expect(rendered).to have_selector("h1", text: I18n.t("activities.document_uploads.new.title", name: activity.employer_name), exact_text: true)
      end

      it "keeps the unpaid document suggestions in an accordion" do
        expect(rendered).to have_button(I18n.t("activities.employment.unpaid_or_in_kind.document_upload_suggestion_title"))
        expect(rendered).to have_no_selector("#document-upload-suggestions-heading")
        expect(rendered).to have_no_selector("#document-upload-reason")
      end
    end

    context "in an employment-focused flow" do
      let(:employment_focused) { true }

      context "with a community service upload" do
        let(:activity) { create(:volunteering_activity, activity_flow: activity_flow) }
        let(:upload_params) { { community_service_id: activity.id } }

        it "keeps the original community service title" do
          expect(rendered).to have_selector("h1", text: I18n.t("activities.document_uploads.new.title", name: activity.document_upload_object_title), exact_text: true)
        end
      end

      it "uses the new title" do
        expect(rendered).to have_selector("h1", text: I18n.t("activities.document_uploads.new.employment_or_unpaid.title", name: activity.employer_name), exact_text: true)
      end

      it "shows the document suggestions as a list without an accordion" do
        suggestions = rendered.find("#document-upload-suggestions")

        expect(suggestions).to have_selector("h2", text: I18n.t("activities.document_uploads.new.employment_or_unpaid.suggestions_heading"), exact_text: true, normalize_ws: true)
        expect(suggestions.all("li").map { |item| item.text(normalize_ws: true) }).to eq(I18n.t("activities.document_uploads.new.employment_focused.suggestions"))
        expect(suggestions).to have_no_selector("button")
      end

      it "explains why documents are needed between the list and continue button" do
        reason = rendered.find("#document-upload-reason")

        expect(reason).to have_button(I18n.t("activities.document_uploads.new.employment_or_unpaid.upload_reason_title"))
        expect(reason).to have_text(I18n.t("activities.document_uploads.new.employment_or_unpaid.upload_reason_body", agency_name: I18n.t("shared.agency_full_name.sandbox")), normalize_ws: true)
        expect(rendered.all("#document-upload-suggestions, #document-upload-reason, #document-upload-continue", visible: :all).map { |element| element[:id] })
          .to eq(%w[document-upload-suggestions document-upload-reason document-upload-continue])
      end

      context "with in-kind work" do
        let(:compensation_type) { :unpaid_or_in_kind }

        it "uses the new title" do
          expect(rendered).to have_selector("h1", text: I18n.t("activities.document_uploads.new.employment_or_unpaid.title", name: activity.employer_name), exact_text: true)
        end

        it "shows the same always-visible document list" do
          suggestions = rendered.find("#document-upload-suggestions")

          expect(suggestions.all("li").map { |item| item.text(normalize_ws: true) }).to eq(I18n.t("activities.document_uploads.new.employment_focused.suggestions"))
          expect(suggestions).to have_no_selector("button")
        end
      end
    end

    context "in an unpaid-work-only flow" do
      let(:unpaid_work_only) { true }
      let(:compensation_type) { :unpaid_or_in_kind }

      it "uses the new title" do
        expect(rendered).to have_selector("h1", text: I18n.t("activities.document_uploads.new.employment_or_unpaid.title", name: activity.employer_name), exact_text: true)
      end

      it "shows the unpaid document suggestions as a list without an accordion" do
        suggestions = rendered.find("#document-upload-suggestions")

        expect(suggestions).to have_selector("h2", text: I18n.t("activities.document_uploads.new.employment_or_unpaid.suggestions_heading"), exact_text: true, normalize_ws: true)
        expect(suggestions.all("li").map { |item| item.text(normalize_ws: true) }).to eq(I18n.t("activities.document_uploads.new.unpaid_work_only.suggestions"))
        expect(suggestions).to have_no_selector("button")
      end

      it "shows the same explanation between the list and continue button" do
        reason = rendered.find("#document-upload-reason")

        expect(reason).to have_button(I18n.t("activities.document_uploads.new.employment_or_unpaid.upload_reason_title"))
        expect(reason).to have_text(I18n.t("activities.document_uploads.new.employment_or_unpaid.upload_reason_body", agency_name: I18n.t("shared.agency_full_name.sandbox")), normalize_ws: true)
        expect(rendered.all("#document-upload-suggestions, #document-upload-reason, #document-upload-continue", visible: :all).map { |element| element[:id] })
          .to eq(%w[document-upload-suggestions document-upload-reason document-upload-continue])
      end

      context "with a community service upload" do
        let(:activity) { create(:volunteering_activity, activity_flow: activity_flow) }
        let(:upload_params) { { community_service_id: activity.id } }

        it "keeps the original community service title" do
          expect(rendered).to have_selector("h1", text: I18n.t("activities.document_uploads.new.title", name: activity.document_upload_object_title), exact_text: true)
        end

        it "keeps the community service document accordion" do
          expect(rendered).to have_button(I18n.t("activities.document_uploads.new.suggestion_title"))
          expect(rendered).to have_no_selector("#document-upload-suggestions-heading")
          expect(rendered).to have_no_selector("#document-upload-reason")
          expect(rendered).to have_no_text(I18n.t("activities.document_uploads.new.unpaid_work_only.suggestions").first)
        end
      end
    end
  end

  describe "GET #new" do
    let(:partial_education_activity) do
      create(
        :education_activity,
        activity_flow: activity_flow,
        data_source: :partially_self_attested,
        status: :succeeded
      )
    end

    it_behaves_like "an activity header controlled by employment focus", :activity_flow, -> { get :new, params: { employment_id: create(:employment_activity, activity_flow: activity_flow).id } }

    it "renders the upload form for a volunteering activity" do
      volunteering_activity = create(
        :volunteering_activity,
        activity_flow: activity_flow,
        organization_name: "Local Food Bank",
      )
      create(:volunteering_activity_month, volunteering_activity: volunteering_activity, hours: 6)

      get :new, params: { community_service_id: volunteering_activity.id }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("activities.document_uploads.new.title", name: "Local Food Bank"))
      expect(response.body).to include(I18n.t("shared.hours", count: 6))
      expect(response.body).to include(activities_flow_community_service_document_uploads_path)
      expect(response.body).not_to include(I18n.t("activities.document_uploads.heading_previous", document_count: 0))
      expect(response.body).to include(I18n.t("activities.document_uploads.new.input_label"))

      rendered = Capybara.string(response.body)
      upload_form = rendered.find("form[data-controller='document-upload']", visible: :all)
      ordered_elements = upload_form.all(
        "[data-document-upload-target='listSection'], input[type='file']",
        visible: :all
      )
      expect(ordered_elements.map { |element| element[:"data-document-upload-target"] })
        .to eq([ "listSection", "input" ])
      expect(upload_form[:"data-document-upload-error-empty-value"])
        .to eq(I18n.t("activities.document_uploads.new.errors.empty"))
      expect(upload_form[:"data-document-upload-error-multiple-files-value"])
        .to eq(I18n.t("activities.document_uploads.new.errors.multiple_files"))
    end

    it "gives the client-side scan-rejection tracking its event prefix and activity context" do
      volunteering_activity = create(:volunteering_activity, activity_flow: activity_flow)
      create(:volunteering_activity_month, volunteering_activity: volunteering_activity, hours: 6)

      get :new, params: { community_service_id: volunteering_activity.id }

      rendered = Capybara.string(response.body)
      upload_form = rendered.find("form[data-controller='document-upload']", visible: :all)

      expect(upload_form[:"data-document-upload-track-event-prefix-value"]).to eq("CommunityService")
      expect(JSON.parse(upload_form[:"data-document-upload-track-attributes-value"]))
        .to eq({ "volunteering_activity_id" => volunteering_activity.id })
    end

    it "uses the current agency's document upload configuration" do
      volunteering_activity = create(:volunteering_activity, activity_flow: activity_flow)
      create(:volunteering_activity_month, volunteering_activity: volunteering_activity, hours: 6)
      client_agency = Rails.application.config.client_agencies[activity_flow.cbv_applicant.client_agency_id]
      allowed_content_types = client_agency.allowed_document_content_types.join(",")
      allowed_types = controller.helpers.document_upload_allowed_types_sentence(client_agency)

      get :new, params: { community_service_id: volunteering_activity.id }

      rendered = Capybara.string(response.body)
      upload_form = rendered.find("form[data-controller='document-upload']", visible: :all)
      file_input = upload_form.find("input[type='file']", visible: :all)

      expect(upload_form[:"data-document-upload-max-file-size-value"])
        .to eq(client_agency.max_document_upload_size_bytes.to_s)
      expect(upload_form[:"data-document-upload-allowed-types-value"]).to eq(allowed_content_types)
      expect(file_input[:accept]).to eq(allowed_content_types)
      expect(rendered).to have_text(
        I18n.t("activities.document_uploads.new.input_hint", types: allowed_types)
      )
    end

    it "shows the Save changes label and preserves from_review in the form action when from_review is set" do
      volunteering_activity = create(:volunteering_activity, activity_flow: activity_flow)
      create(:volunteering_activity_month, volunteering_activity: volunteering_activity, hours: 6)

      get :new, params: { community_service_id: volunteering_activity.id, from_review: 1 }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("activities.hub.save"))
      expect(response.body).to include(activities_flow_community_service_document_uploads_path(from_review: 1))
    end

    it "renders the upload form for a work program activity" do
      work_program_activity = create(
        :work_program_activity,
        activity_flow: activity_flow,
        program_name: "Resume Workshop",
        hours: 10
      )

      get :new, params: { work_program_id: work_program_activity.id }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("activities.document_uploads.new.title", name: "Resume Workshop"))
      expect(response.body).to include(I18n.t("shared.hours", count: 10))
      expect(response.body).to include(activities_flow_work_program_document_uploads_path)
    end

    it "renders the upload form for an education activity" do
      education_activity = create(
        :education_activity,
        :with_self_attested_term,
        activity_flow: activity_flow,
        school_name: "University of Illinois"
      )

      get :new, params: { education_id: education_activity.id }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("activities.document_uploads.new.title", name: "University of Illinois"))
      expect(response.body).to include(activities_flow_education_document_uploads_path)
      expect(response.body).to include(I18n.t("activities.document_uploads.new.education.suggestions_html"))
    end

    context "with manual education upload details" do
      let(:education_activity) do
        create(:education_activity, :with_self_attested_term, activity_flow: activity_flow,
          self_attested_term_start: Date.new(2026, 1, 5), self_attested_term_end: Date.new(2026, 5, 15),
          self_attested_enrollment_status: "less_than_half_time", credit_hours: 3.5)
      end
      let(:rendered) { Capybara.string(response.body) }

      before { get :new, params: { education_id: education_activity.id } }

      it "shows four bullets with bold labels and plain dates, enrollment, and credits" do
        expect(rendered).to have_text(I18n.t("activities.document_uploads.new.education.description"))
        expect(rendered).to have_selector("li", text: "#{I18n.t("activities.document_uploads.new.education.term_start")}: 01/05/2026", normalize_ws: true)
        expect(rendered).to have_selector("li", text: "#{I18n.t("activities.document_uploads.new.education.term_end")}: 05/15/2026", normalize_ws: true)
        expect(rendered).to have_selector("li", text: "#{I18n.t("activities.document_uploads.new.education.enrollment_status")}: #{education_activity.self_attested_enrollment_status_display}", normalize_ws: true)
        expect(rendered).to have_selector("li", text: "#{I18n.t("activities.document_uploads.new.education.credit_hours")}: 3.5", normalize_ws: true)
        expect(rendered.all("main li strong").map(&:text)).to eq([
          I18n.t("activities.document_uploads.new.education.term_start"),
          I18n.t("activities.document_uploads.new.education.term_end"),
          I18n.t("activities.document_uploads.new.education.enrollment_status"),
          I18n.t("activities.document_uploads.new.education.credit_hours")
        ])
      end

      context "with an existing upload" do
        before do
          education_activity.document_uploads.attach(
            io: StringIO.new("%PDF-1.4"), filename: "transcript.pdf", content_type: "application/pdf"
          )
          get :new, params: { education_id: education_activity.id }
        end

        it "places existing and newly selected documents after the upload input" do
          input = rendered.find("input[type='file']", visible: :all)
          expect(input).to have_xpath("following::h2", text: I18n.t("activities.document_uploads.heading_previous", document_count: 1))
          expect(input).to have_xpath("following::div[@data-document-upload-target='listSection']", visible: :all)
        end
      end

      it "suggests exactly the five supporting documents" do
        suggestions = rendered.find("#document-upload-suggestions", visible: :all)
        expect(suggestions).to have_text(I18n.t("activities.document_uploads.new.education.suggestion_title"))
        expected_documents = Capybara.string(I18n.t("activities.document_uploads.new.education.suggestions_html"))
        expect(suggestions.all("li", visible: :all).map(&:text)).to eq(expected_documents.all("li").map(&:text))
      end
    end

    context "with a self-attested education term" do
      let(:education_activity) do
        create(:education_activity, activity_flow: activity_flow, data_source: :fully_self_attested,
          school_name: "Test University", self_attested_term_start: activity_flow.reporting_months.first - 1.month,
          self_attested_term_end: activity_flow.reporting_months.last,
          self_attested_enrollment_status: "less_than_half_time", credit_hours: 3.5)
      end
      let(:navigation_params) { {} }
      let(:rendered) { Capybara.string(response.body) }

      before { get :new, params: { education_id: education_activity.id }.merge(navigation_params) }

      it "links back to the term form" do
        expect(assigns(:back_url)).to eq(edit_activities_flow_education_add_your_term_path(education_id: education_activity))
      end

      context "when editing from review" do
        let(:navigation_params) { { from_review: 1, from_edit: 1 } }

        it "preserves review and hub navigation in the back link" do
          expect(rendered).to have_link(I18n.t("activities.activity_header_component.back"),
            href: edit_activities_flow_education_add_your_term_path(education_id: education_activity, from_review: 1, from_edit: 1))
        end

        it "preserves review and hub navigation when saving uploads" do
          expect(rendered).to have_button(I18n.t("activities.hub.save"))
          expect(rendered).to have_selector("form[action='#{activities_flow_education_document_uploads_path(education_id: education_activity, from_review: 1, from_edit: 1)}']")
        end
      end
    end

    context "with NSC education" do
      let(:education_activity) { create(:education_activity, activity_flow: activity_flow, data_source: data_source) }
      let(:navigation_params) { {} }
      let(:rendered) do
        get :new, params: { education_id: education_activity.id }.merge(navigation_params)
        Capybara.string(response.body)
      end

      context "when validated" do
        let(:data_source) { :validated }

        it "links back to the hub" do
          expect(rendered).to have_link(I18n.t("activities.activity_header_component.back"), href: activities_flow_root_path)
        end

        context "with sufficient enrollment" do
          let(:education_activity) do
            activity = create(:education_activity, activity_flow: activity_flow, data_source: data_source, status: :succeeded)
            create(:nsc_enrollment_term, education_activity: activity, enrollment_status: "full_time",
              term_begin: activity_flow.reporting_months.first, term_end: activity_flow.reporting_months.last.end_of_month)
            activity
          end

          it "links back to review and submit" do
            expect(rendered).to have_link(I18n.t("activities.activity_header_component.back"), href: activities_flow_summary_path)
          end
        end
      end

      context "when partially self-attested" do
        let(:data_source) { :partially_self_attested }
        let(:education_activity) do
          create(:education_activity, activity_flow: activity_flow, data_source: data_source, draft: true)
        end
        let(:term) do
          create(:nsc_enrollment_term, :less_than_half_time, education_activity: education_activity,
            credit_hours: 3, term_begin: activity_flow.reporting_months.first,
            term_end: activity_flow.reporting_months.last.end_of_month)
        end

        before { term }

        it "links back to the credit hours form" do
          expect(rendered).to have_link(I18n.t("activities.activity_header_component.back"),
            href: edit_activities_flow_education_term_credit_hour_path(education_id: education_activity, id: 0))
        end

        it "preserves the draft activity and saved credit hours" do
          get :new, params: { education_id: education_activity.id }

          expect(education_activity.reload).to be_draft
          expect(term.reload.credit_hours).to eq(3)
        end

        context "with multiple terms" do
          before do
            create(:nsc_enrollment_term, :less_than_half_time, education_activity: education_activity,
              term_begin: activity_flow.reporting_months.first, term_end: activity_flow.reporting_months.last.end_of_month)
            create(:nsc_enrollment_term, education_activity: education_activity, enrollment_status: :full_time)
            create(:nsc_enrollment_term, :less_than_half_time, education_activity: education_activity,
              term_begin: activity_flow.reporting_months.first - 2.years, term_end: activity_flow.reporting_months.first - 1.year)
          end

          it "links to the last credit hours page using only applicable terms" do
            expect(rendered).to have_link(I18n.t("activities.activity_header_component.back"),
              href: edit_activities_flow_education_term_credit_hour_path(education_id: education_activity, id: 1))
          end
        end

        context "when editing from review" do
          let(:navigation_params) { { from_review: 1, from_edit: 1 } }

          it "preserves the review and edit context" do
            expect(rendered).to have_link(I18n.t("activities.activity_header_component.back"),
              href: edit_activities_flow_education_term_credit_hour_path(
                education_id: education_activity, id: 0, from_review: 1, from_edit: 1))
          end
        end
      end

      context "when partially self-attested without applicable credit hours terms" do
        let(:data_source) { :partially_self_attested }

        it "links back to the hub when there are no terms" do
          expect(rendered).to have_link(I18n.t("activities.activity_header_component.back"), href: activities_flow_root_path)
        end

        context "with terms outside the reporting window" do
          before do
            create(:nsc_enrollment_term, :less_than_half_time, education_activity: education_activity,
              term_begin: activity_flow.reporting_months.first - 2.years, term_end: activity_flow.reporting_months.first - 1.year)
          end

          it "links back to the hub instead of an invalid credit hours page" do
            expect(rendered).to have_link(I18n.t("activities.activity_header_component.back"), href: activities_flow_root_path)
          end
        end

        context "with sufficient enrollment" do
          before do
            education_activity.update!(status: :succeeded)
            create(:nsc_enrollment_term, education_activity: education_activity, enrollment_status: :half_time,
              term_begin: activity_flow.reporting_months.first, term_end: activity_flow.reporting_months.last.end_of_month)
          end

          it "links back to review and submit" do
            expect(rendered).to have_link(I18n.t("activities.activity_header_component.back"), href: activities_flow_summary_path)
          end
        end
      end
    end

    context "employment scope" do
      let(:employment_activity) { create(:employment_activity, activity_flow: activity_flow) }
      let(:tracked_flow) { activity_flow }
      let(:perform_tracked_action) { get :new, params: { employment_id: employment_activity.id } }

      it_behaves_like "tracks an event", TrackEvent::EmploymentDocumentUploadViewed,
        extra_attributes: -> { { employment_activity_id: kind_of(Integer) } }
    end

    context "education scope" do
      let(:education_activity) do
        create(:education_activity, activity_flow: activity_flow, data_source: :fully_self_attested, school_name: "Test University")
      end
      let(:tracked_flow) { activity_flow }
      let(:perform_tracked_action) { get :new, params: { education_id: education_activity.id } }

      it_behaves_like "tracks an event", TrackEvent::EducationDocumentUploadViewed,
        extra_attributes: -> { { education_activity_id: kind_of(Integer) } }
    end

    context "community service scope" do
      let(:volunteering_activity) { create(:volunteering_activity, activity_flow: activity_flow) }
      let(:tracked_flow) { activity_flow }
      let(:perform_tracked_action) { get :new, params: { community_service_id: volunteering_activity.id } }

      it_behaves_like "tracks an event", TrackEvent::CommunityServiceDocumentUploadViewed,
        extra_attributes: -> { { volunteering_activity_id: kind_of(Integer) } }
    end

    it "renders the upload form for an employment activity" do
      employment_activity = create(:employment_activity, activity_flow: activity_flow)
      month_record = create(:employment_activity_month, employment_activity: employment_activity, hours: 18)

      get :new, params: { employment_id: employment_activity.id }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("activities.document_uploads.new.title", name: employment_activity.employer_name))
      expect(response.body).to include(
        I18n.t(
          "activities.employment.document_upload_month_detail",
          gross_income: ActiveSupport::NumberHelper.number_to_currency(month_record.gross_income),
          hours: I18n.t("shared.hours", count: 18)
        )
      )
      expect(response.body).to include(activities_flow_income_employment_document_uploads_path)
      expect(Capybara.string(response.body)).to have_selector(
        "button", text: I18n.t("activities.document_uploads.new.suggestion_title")
      )
      expect(response.body).to include(I18n.t("activities.employment.document_upload_suggestion_text_html"))
    end

    it "renders only selected employment months in chronological order" do
      tokenized_flow = create(
        :activity_flow,
        activity_flow_invitation: create(:activity_flow_invitation),
        reporting_window_months: 3
      )
      session[:flow_id] = tokenized_flow.id
      employment_activity = create(:employment_activity, activity_flow: tokenized_flow)
      first_month, second_month, third_month = tokenized_flow.reporting_months
      employment_activity.update!(selected_months: [ third_month, first_month ])
      [ third_month, second_month, first_month ].each do |month|
        create(:employment_activity_month, employment_activity: employment_activity, month: month)
      end

      get :new, params: { employment_id: employment_activity.id }

      rendered = Capybara.string(response.body)
      displayed_months = rendered.all("main li strong").map(&:text)
      expect(displayed_months).to eq([
        I18n.l(first_month, format: :month),
        I18n.l(third_month, format: :month)
      ])
      expect(rendered).to have_no_text(I18n.l(second_month, format: :month))
    end

    it "renders selected unpaid work months with hours and supporting document guidance" do
      tokenized_flow = create(
        :activity_flow,
        activity_flow_invitation: create(:activity_flow_invitation),
        reporting_window_months: 3
      )
      session[:flow_id] = tokenized_flow.id
      employment_activity = create(:employment_activity, activity_flow: tokenized_flow, compensation_type: :unpaid_or_in_kind)
      first_month, second_month, third_month = tokenized_flow.reporting_months
      employment_activity.update!(selected_months: [ third_month, first_month ])
      [ [ first_month, 12 ], [ second_month, 99 ], [ third_month, 8 ] ].each do |month, hours|
        create(:employment_activity_month, employment_activity: employment_activity, month: month, hours: hours, gross_income: 500)
      end

      get :new, params: { employment_id: employment_activity.id }

      rendered = Capybara.string(response.body)
      expect(rendered).to have_text(
        "#{I18n.l(first_month, format: :month)} (#{I18n.t("shared.hours", count: 12)})",
        normalize_ws: true
      )
      expect(rendered).to have_text(
        "#{I18n.l(third_month, format: :month)} (#{I18n.t("shared.hours", count: 8)})",
        normalize_ws: true
      )
      expect(rendered).to have_no_text(I18n.l(second_month, format: :month))
      expect(rendered).to have_no_text(ActiveSupport::NumberHelper.number_to_currency(500))
      expect(rendered).to have_selector(
        "button", text: I18n.t("activities.employment.unpaid_or_in_kind.document_upload_suggestion_title")
      )
      expect(response.body).to include(
        I18n.t("activities.employment.unpaid_or_in_kind.document_upload_suggestion_text_html")
      )
    end

    context "with partially self-attested education upload details" do
      let(:activity_flow) do
        create(:activity_flow, activity_flow_invitation: create(:activity_flow_invitation),
          reporting_window_months: 1, education_activities_count: 0,
          volunteering_activities_count: 0, work_program_activities_count: 0)
      end
      let(:enrollment_status) { "enrolled" }
      let(:supplemental_status) { "less_than_half_time" }
      let(:credit_hours) { 2.5 }
      let(:term) do
        create(:nsc_enrollment_term, education_activity: partial_education_activity, school_name: "University of Illinois",
          enrollment_status: enrollment_status, supplemental_enrollment_status: supplemental_status, credit_hours: credit_hours)
      end
      let(:term_label) do
        I18n.t("activities.education.document_upload_term_label", school_name: term.school_name,
          start_date: I18n.l(term.term_begin, format: :short), end_date: I18n.l(term.term_end, format: :short))
      end
      let(:rendered) { Capybara.string(response.body) }

      before do
        term
        get :new, params: { education_id: partial_education_activity.id }
      end

      it "shows the school's upload title" do
        expect(rendered).to have_selector("h1", text: I18n.t("activities.document_uploads.new.title", name: term.school_name))
      end

      it "shows the school, term dates, supplied enrollment level, and fractional credits" do
        expect(rendered).to have_selector("li strong", text: term_label)
        expect(rendered).to have_selector("li",
          text: "#{term_label} #{I18n.t("activities.education.add_your_term.edit.enrollment_status_options.less_than_half_time")}, #{I18n.t("shared.credit_hours", count: credit_hours)}",
          exact_text: true, normalize_ws: true)
      end

      it "suggests the five education supporting documents" do
        suggestions = rendered.find("#document-upload-suggestions", visible: :all)
        expect(suggestions).to have_text(I18n.t("activities.document_uploads.new.education.suggestion_title"))
        expected_documents = Capybara.string(I18n.t("activities.document_uploads.new.education.suggestions_html"))
        expect(suggestions.all("li", visible: :all).map(&:text)).to eq(expected_documents.all("li").map(&:text))
      end

      context "when the applicant is unsure of their enrollment level" do
        let(:supplemental_status) { "unknown" }

        it "shows the unsure answer and fractional credits" do
          expect(rendered).to have_selector("li",
            text: "#{term_label} #{I18n.t("activities.education.add_your_term.edit.enrollment_status_options.unknown")}, #{I18n.t("shared.credit_hours", count: credit_hours)}",
            exact_text: true, normalize_ws: true)
        end
      end

      context "when the applicant supplies half-time enrollment" do
        let(:supplemental_status) { "half_time" }
        let(:credit_hours) { nil }

        it "shows the supplied status on its own" do
          expect(rendered).to have_selector("li",
            text: "#{term_label} #{I18n.t("activities.education.add_your_term.edit.enrollment_status_options.half_time")}",
            exact_text: true, normalize_ws: true)
        end
      end

      context "when the applicant supplies full-time enrollment" do
        let(:supplemental_status) { "full_time" }
        let(:credit_hours) { nil }

        it "shows the supplied status on its own" do
          expect(rendered).to have_selector("li",
            text: "#{term_label} #{I18n.t("activities.education.add_your_term.edit.enrollment_status_options.full_time")}",
            exact_text: true, normalize_ws: true)
        end
      end

      context "when the applicant reports no classes for an enrolled term" do
        let(:supplemental_status) { nil }
        let(:credit_hours) { 0 }

        it "shows the saved zero credits and an inapplicable enrollment level" do
          expect(rendered).to have_selector("li",
            text: "#{term_label} #{I18n.t("shared.not_applicable")}, #{I18n.t("shared.credit_hours", count: credit_hours)}",
            exact_text: true, normalize_ws: true)
        end
      end

      context "when NSC reports less-than-half-time enrollment" do
        let(:enrollment_status) { "less_than_half_time" }
        let(:supplemental_status) { nil }

        it "shows NSC's enrollment status and the supplied credits" do
          expect(rendered).to have_selector("li",
            text: "#{term_label} #{I18n.t("components.enrollment_term_table_component.status.less_than_half_time")}, #{I18n.t("shared.credit_hours", count: credit_hours)}",
            exact_text: true, normalize_ws: true)
        end
      end

      context "with multiple schools" do
        let(:other_term) do
          create(:nsc_enrollment_term, :less_than_half_time, education_activity: partial_education_activity,
            school_name: "College B", credit_hours: 3.25)
        end

        before do
          other_term
          get :new, params: { education_id: partial_education_activity.id }
        end

        it "uses the generic title and lists both schools on the same upload page" do
          expect(rendered).to have_selector("h1", text: I18n.t("activities.document_uploads.new.title_generic"), exact_text: true)
          expect(rendered).to have_selector("li", text: term.school_name)
          expect(rendered).to have_selector("li", text: other_term.school_name)
          expect(rendered).to have_text(I18n.t("shared.credit_hours", count: ApplicationHelper.format_decimal_amount(other_term.credit_hours)))
        end
      end
    end

    it "renders previously uploaded documents in the uploaded documents area" do
      volunteering_activity = create(
        :volunteering_activity,
        activity_flow: activity_flow,
        organization_name: "Local Food Bank",
      )
      create(:volunteering_activity_month, volunteering_activity: volunteering_activity, hours: 6)
      volunteering_activity.document_uploads.attach(
        io: StringIO.new("%PDF-1.4"),
        filename: "verification.pdf",
        content_type: "application/pdf"
      )

      get :new, params: { community_service_id: volunteering_activity.id }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("activities.document_uploads.heading_previous", document_count: 1))
      expect(response.body).to include("verification.pdf")
      expect(response.body).to include(I18n.t("activities.document_uploads.remove_file"))
      expect(response.body).to include("file_present")
    end
  end

  describe "POST #create" do
    it "redirects to review for volunteering when no upload params are provided" do
      volunteering_activity = create(:volunteering_activity, activity_flow: activity_flow)

      post :create, params: { community_service_id: volunteering_activity.id }

      expect(response).to redirect_to(review_activities_flow_community_service_path(id: volunteering_activity))
    end

    it "attaches uploaded documents to the activity" do
      volunteering_activity = create(:volunteering_activity, activity_flow: activity_flow)
      upload = Rack::Test::UploadedFile.new(
        StringIO.new("%PDF-1.4"),
        "application/pdf",
        original_filename: "verification.pdf"
      )

      expect do
        post :create, params: {
          community_service_id: volunteering_activity.id,
          activity: { document_uploads: [ upload ] }
        }
      end.to change { volunteering_activity.reload.document_uploads.count }.by(1)

      expect(response).to redirect_to(review_activities_flow_community_service_path(id: volunteering_activity))
    end

    it "redirects to review for education when no upload params are provided" do
      education_activity = create(:education_activity, activity_flow: activity_flow, data_source: :fully_self_attested, school_name: "University of Illinois")

      post :create, params: { education_id: education_activity.id }

      expect(response).to redirect_to(review_activities_flow_education_path(id: education_activity))
    end

    it "redirects to review for work program when no upload params are provided" do
      work_program_activity = create(:work_program_activity, activity_flow: activity_flow)

      post :create, params: { work_program_id: work_program_activity.id }

      expect(response).to redirect_to(review_activities_flow_work_program_path(id: work_program_activity))
    end

    it "redirects to review for employment when no upload params are provided" do
      employment_activity = create(:employment_activity, activity_flow: activity_flow)

      post :create, params: { employment_id: employment_activity.id }

      expect(response).to redirect_to(review_activities_flow_income_employment_path(id: employment_activity))
    end

    context "employment scope tracking" do
      let(:employment_activity) { create(:employment_activity, activity_flow: activity_flow) }
      let(:tracked_flow) { activity_flow }
      let(:perform_tracked_action) { post :create, params: { employment_id: employment_activity.id } }

      it_behaves_like "tracks an event", TrackEvent::EmploymentDocumentUploadSubmitted,
        extra_attributes: -> { { employment_activity_id: kind_of(Integer), document_count: 0 } }
    end

    context "education scope tracking" do
      let(:education_activity) do
        create(:education_activity, activity_flow: activity_flow, data_source: :fully_self_attested, school_name: "Test University")
      end
      let(:tracked_flow) { activity_flow }
      let(:perform_tracked_action) { post :create, params: { education_id: education_activity.id } }

      it_behaves_like "tracks an event", TrackEvent::EducationDocumentUploadSubmitted,
        extra_attributes: -> { { education_activity_id: kind_of(Integer), document_count: 0 } }
    end

    context "community service scope tracking" do
      let(:volunteering_activity) { create(:volunteering_activity, activity_flow: activity_flow) }
      let(:tracked_flow) { activity_flow }
      let(:perform_tracked_action) { post :create, params: { community_service_id: volunteering_activity.id } }

      it_behaves_like "tracks an event", TrackEvent::CommunityServiceDocumentUploadSubmitted,
        extra_attributes: -> { { volunteering_activity_id: kind_of(Integer), document_count: 0 } }
    end

    context "when an attached document failed the security scan" do
      let(:volunteering_activity) { create(:volunteering_activity, activity_flow: activity_flow) }
      let(:blob) do
        ActiveStorage::Blob.create_and_upload!(
          io: StringIO.new("%PDF-1.4"),
          filename: "encrypted.pdf",
          content_type: "application/pdf",
          service_name: PresignedUploadService::SERVICE_NAME
        )
      end

      before do
        allow(DocumentScanStatusService).to receive(:call)
          .and_return(DocumentScanStatusService::Result.new(DocumentScanStatusService::REJECTED, "encrypted"))
      end

      it "purges the rejected upload and re-renders with an error" do
        expect {
          post :create, params: {
            community_service_id: volunteering_activity.id,
            activity: { document_uploads: [ blob.signed_id ] }
          }
        }.not_to change(ActiveStorage::Blob, :count)

        expect(response).to render_template(:new)
        expect(flash.now[:alert]).to include("encrypted.pdf")
        expect(volunteering_activity.reload.document_uploads).to be_empty
      end

      context "scan rejection tracking" do
        let(:tracked_flow) { activity_flow }
        let(:perform_tracked_action) do
          post :create, params: {
            community_service_id: volunteering_activity.id,
            activity: { document_uploads: [ blob.signed_id ] }
          }
        end

        it_behaves_like "tracks an event", TrackEvent::CommunityServiceDocumentUploadScanRejected,
          extra_attributes: -> { { volunteering_activity_id: kind_of(Integer), rejected_count: 1 } }
      end
    end

    it "does not track EducationDocumentUploadSubmitted when the update fails" do
      education_activity = create(
        :education_activity,
        activity_flow: activity_flow,
        data_source: :fully_self_attested,
        school_name: "Test University"
      )
      allow_any_instance_of(EducationActivity).to receive(:update).and_return(false)

      expect(EventTrackingJob).not_to receive(:perform_later).with(
        TrackEvent::EducationDocumentUploadSubmitted, anything, anything
      )

      post :create, params: {
        education_id: education_activity.id,
        activity: { document_uploads: [ "existing-upload-token" ] }
      }
    end

    it "does not track CommunityServiceDocumentUploadSubmitted when the update fails" do
      volunteering_activity = create(:volunteering_activity, activity_flow: activity_flow)
      allow_any_instance_of(VolunteeringActivity).to receive(:update).and_return(false)

      expect(EventTrackingJob).not_to receive(:perform_later).with(
        TrackEvent::CommunityServiceDocumentUploadSubmitted, anything, anything
      )

      post :create, params: {
        community_service_id: volunteering_activity.id,
        activity: { document_uploads: [ "existing-upload-token" ] }
      }
    end

    it "does not track EmploymentDocumentUploadSubmitted when the update fails" do
      employment_activity = create(:employment_activity, activity_flow: activity_flow)
      allow_any_instance_of(EmploymentActivity).to receive(:update).and_return(false)

      expect(EventTrackingJob).not_to receive(:perform_later).with(
        TrackEvent::EmploymentDocumentUploadSubmitted, anything, anything
      )

      post :create, params: {
        employment_id: employment_activity.id,
        activity: { document_uploads: [ "existing-upload-token" ] }
      }
    end

    it "renders new when the update fails" do
      work_program_activity = create(:work_program_activity, activity_flow: activity_flow)
      allow_any_instance_of(WorkProgramActivity).to receive(:update).and_return(false)

      post :create, params: {
        work_program_id: work_program_activity.id,
        activity: { document_uploads: [ "existing-upload-token" ] }
      }

      expect(response).to render_template(:new)
      expect(response).to have_http_status(:ok)
    end

    context "with a file uploaded directly to the quarantine bucket" do
      let(:volunteering_activity) { create(:volunteering_activity, activity_flow: activity_flow) }

      let(:checksum) { Digest::SHA256.base64digest("%PDF-1.4") }

      let(:signed_id) do
        client_agency = Rails.application.config.client_agencies[activity_flow.cbv_applicant.client_agency_id]
        upload = PresignedUploadService.new(client_agency: client_agency, activity_flow: activity_flow).call([
          { filename: "verification.pdf", content_type: "application/pdf", byte_size: 8, checksum: checksum }
        ]).first
        # Simulate the browser's direct-to-S3 PUT that would have already
        # completed by the time a signed_id reaches this action, so this
        # upload's scan status resolves (clean, locally) instead of staying
        # "pending" and getting purged by purge_rejected_uploads!.
        ActiveStorage::Blob.services.fetch(PresignedUploadService::SERVICE_NAME)
          .upload(ActiveStorage::Blob.find_signed!(upload[:signed_id]).key, StringIO.new("%PDF-1.4"))
        upload[:signed_id]
      end

      it "attaches the blob the policy endpoint already created" do
        expect do
          post :create, params: {
            community_service_id: volunteering_activity.id,
            activity: { document_uploads: [ signed_id ] }
          }
        end.to change { volunteering_activity.reload.document_uploads.count }.by(1)

        blob = volunteering_activity.document_uploads.last.blob

        expect(blob).to eq(ActiveStorage::Blob.find_signed!(signed_id))
        expect(blob.service_name).to eq(PresignedUploadService::SERVICE_NAME.to_s)
        expect(blob.filename.to_s).to eq("verification.pdf")
      end

      it "keeps previously attached files alongside the new upload" do
        volunteering_activity.document_uploads.attach(
          io: StringIO.new("%PDF-1.4"),
          filename: "existing.pdf",
          content_type: "application/pdf"
        )
        existing = volunteering_activity.document_uploads.first

        post :create, params: {
          community_service_id: volunteering_activity.id,
          activity: { document_uploads: [ existing.signed_id, signed_id ] }
        }

        expect(volunteering_activity.reload.document_uploads.map { |u| u.filename.to_s })
          .to contain_exactly("existing.pdf", "verification.pdf")
      end
    end
  end

  describe "DELETE #destroy" do
    it "removes an uploaded volunteering document and redirects back to the upload page" do
      volunteering_activity = create(:volunteering_activity, activity_flow: activity_flow)
      volunteering_activity.document_uploads.attach(
        io: StringIO.new("%PDF-1.4"),
        filename: "verification.pdf",
        content_type: "application/pdf"
      )
      attachment_id = volunteering_activity.document_uploads_attachments.first.id

      expect do
        delete :destroy, params: { community_service_id: volunteering_activity.id, id: attachment_id }
      end.to change { volunteering_activity.reload.document_uploads.count }.by(-1)

      expect(response).to redirect_to(
        new_activities_flow_community_service_document_upload_path(community_service_id: volunteering_activity)
      )
    end

    it "removes an uploaded work program document and redirects back to the upload page" do
      work_program_activity = create(:work_program_activity, activity_flow: activity_flow)
      work_program_activity.document_uploads.attach(
        io: StringIO.new("%PDF-1.4"),
        filename: "verification.pdf",
        content_type: "application/pdf"
      )
      attachment_id = work_program_activity.document_uploads_attachments.first.id

      expect do
        delete :destroy, params: { work_program_id: work_program_activity.id, id: attachment_id }
      end.to change { work_program_activity.reload.document_uploads.count }.by(-1)

      expect(response).to redirect_to(
        new_activities_flow_work_program_document_upload_path(work_program_id: work_program_activity)
      )
    end

    it "removes an uploaded education document and redirects back to the upload page" do
      education_activity = create(
        :education_activity,
        activity_flow: activity_flow,
        data_source: :fully_self_attested,
        school_name: "University of Illinois"
      )
      education_activity.document_uploads.attach(
        io: StringIO.new("%PDF-1.4"),
        filename: "verification.pdf",
        content_type: "application/pdf"
      )
      attachment_id = education_activity.document_uploads_attachments.first.id

      expect do
        delete :destroy, params: { education_id: education_activity.id, id: attachment_id }
      end.to change { education_activity.reload.document_uploads.count }.by(-1)

      expect(response).to redirect_to(
        new_activities_flow_education_document_upload_path(education_id: education_activity)
      )
    end

    it "removes an uploaded employment document and redirects back to the upload page" do
      employment_activity = create(:employment_activity, activity_flow: activity_flow)
      employment_activity.document_uploads.attach(
        io: StringIO.new("%PDF-1.4"),
        filename: "verification.pdf",
        content_type: "application/pdf"
      )
      attachment_id = employment_activity.document_uploads_attachments.first.id

      expect do
        delete :destroy, params: { employment_id: employment_activity.id, id: attachment_id }
      end.to change { employment_activity.reload.document_uploads.count }.by(-1)

      expect(response).to redirect_to(
        new_activities_flow_income_employment_document_upload_path(employment_id: employment_activity)
      )
    end

    it "preserves from_review in the redirect when removing during edit-from-review" do
      volunteering_activity = create(:volunteering_activity, activity_flow: activity_flow)
      volunteering_activity.document_uploads.attach(
        io: StringIO.new("%PDF-1.4"),
        filename: "verification.pdf",
        content_type: "application/pdf"
      )
      attachment_id = volunteering_activity.document_uploads_attachments.first.id

      delete :destroy, params: { community_service_id: volunteering_activity.id, id: attachment_id, from_review: 1 }

      expect(response).to redirect_to(
        new_activities_flow_community_service_document_upload_path(community_service_id: volunteering_activity, from_review: 1)
      )
    end

    it "keeps the blob when another activity still has it attached" do
      shared_blob = ActiveStorage::Blob.create!(
        filename: "shared.pdf",
        content_type: "application/pdf",
        byte_size: 8,
        checksum: Digest::SHA256.base64digest("%PDF-1.4"),
        service_name: PresignedUploadService::SERVICE_NAME,
        metadata: { identified: true, analyzed: true }
      )
      first = create(:volunteering_activity, activity_flow: activity_flow)
      second = create(:volunteering_activity, activity_flow: activity_flow)
      first.document_uploads.attach(shared_blob)
      second.document_uploads.attach(shared_blob)

      expect {
        delete :destroy, params: {
          community_service_id: first.id,
          id: first.document_uploads_attachments.first.id
        }
      }.not_to raise_error

      expect(ActiveStorage::Blob.exists?(shared_blob.id)).to be(true)
      expect(second.reload.document_uploads.count).to eq(1)
      expect(first.reload.document_uploads).to be_empty
    end

    it "does not try to delete the object from the quarantine bucket" do
      volunteering_activity = create(:volunteering_activity, activity_flow: activity_flow)
      volunteering_activity.document_uploads.attach(
        io: StringIO.new("%PDF-1.4"),
        filename: "verification.pdf",
        content_type: "application/pdf"
      )
      attachment = volunteering_activity.document_uploads_attachments.first
      blob = attachment.blob

      expect(ActiveStorage::Blob.services.fetch(PresignedUploadService::SERVICE_NAME)).not_to receive(:delete)

      expect do
        delete :destroy, params: { community_service_id: volunteering_activity.id, id: attachment.id }
      end.not_to have_enqueued_job(ActiveStorage::PurgeJob)

      expect(ActiveStorage::Blob.where(id: blob.id)).to be_empty
      expect(volunteering_activity.reload.document_uploads).to be_empty
    end

    context "when an attached document's scan is still pending at submission" do
      let(:volunteering_activity) { create(:volunteering_activity, activity_flow: activity_flow) }
      let(:blob) do
        ActiveStorage::Blob.create_and_upload!(
          io: StringIO.new("%PDF-1.4"),
          filename: "still-scanning.pdf",
          content_type: "application/pdf",
          service_name: PresignedUploadService::SERVICE_NAME
        )
      end

      before do
        allow(DocumentScanStatusService).to receive(:call)
          .and_return(DocumentScanStatusService::Result.new(DocumentScanStatusService::PENDING, nil))
      end

      it "purges the unresolved upload and re-renders with an error, same as a rejection" do
        expect {
          post :create, params: {
            community_service_id: volunteering_activity.id,
            activity: { document_uploads: [ blob.signed_id ] }
          }
        }.not_to change(ActiveStorage::Blob, :count)

        expect(response).to render_template(:new)
        expect(flash.now[:alert]).to include("still-scanning.pdf")
        expect(volunteering_activity.reload.document_uploads).to be_empty
      end
    end
  end
end
