require "rails_helper"

RSpec.describe Activities::SummaryController, type: :controller do
  include_context "activity_hub"

  render_views

  let(:activity_flow) {
    create(
      :activity_flow,
      work_program_activities_count: 0,
      volunteering_activities_count: 0,
      education_activities_count: 0
    )
  }
  let(:other_flow) { create(:activity_flow) }
  let(:test_confirmation_code) { "SANDBOX123" }

  before do
    session[:flow_id] = activity_flow.id
    session[:flow_type] = :activity
  end

  describe "GET #show" do
    context "legal agreement" do
      let(:consent_text) do
        Capybara.string(I18n.t("activities.summary.consent_label_html",
          agency_name: I18n.t("shared.agency_full_name.sandbox"),
          agency_initials: I18n.t("shared.agency_acronym.sandbox"))).text
      end

      before { get :show }

      it "labels the consent checkbox with the agency-specific agreement" do
        expect(Capybara.string(response.body)).to have_selector("label[for='activity_flow_consent_to_submit']",
          text: consent_text, normalize_ws: true)
      end
    end

    context "page introduction" do
      let(:reporting_window_months) { 1 }
      let(:rendered) { Capybara.string(response.body) }
      let(:description) { I18n.t("activities.summary.description", agency_name: I18n.t("shared.agency_full_name.sandbox")) }

      before do
        activity_flow.update!(reporting_window_months: reporting_window_months)
        get :show
      end

      it "renders the heading" do
        expect(rendered).to have_selector("h1", text: I18n.t("activities.summary.title"), exact_text: true, normalize_ws: true)
      end

      it "renders the agency description directly below the heading" do
        expect(rendered).to have_selector("h1 + p", text: description, exact_text: true, normalize_ws: true)
      end

      context "with multiple reporting months" do
        let(:reporting_window_months) { 2 }

        it "renders the agency description directly below the heading" do
          expect(rendered).to have_selector("h1 + p", text: description, exact_text: true, normalize_ws: true)
        end
      end
    end

    context "with a tokenized flow" do
      let(:applicant) { create(:cbv_applicant, first_name: "Lisa", last_name: "Williams") }
      let(:invitation) { create(:activity_flow_invitation, cbv_applicant: applicant) }
      let(:reporting_for_text) {
        I18n.t("activities.reporting_for.text_html", name: "#{applicant.first_name} #{applicant.last_name}")
      }

      before do
        activity_flow.update!(cbv_applicant: applicant, activity_flow_invitation: invitation)
        get :show
      end

      it "keeps the reporting banner on requests without a token parameter" do
        expect(Capybara.string(response.body)).to have_text(reporting_for_text, count: 1)
      end

      it "keeps normal focus timing when there is no consent error" do
        expect(Capybara.string(response.body)).to have_no_selector("[data-error-summary-defer-focus-value='true']")
      end
    end

    it "only shows activities belonging to the current activity flow" do
      visible_volunteering = create(:volunteering_activity, activity_flow: activity_flow, organization_name: "Scoped", hours: 1)
      create(:volunteering_activity, activity_flow: other_flow, organization_name: "Ignored", hours: 2)
      visible_work_program = create(:work_program_activity, activity_flow: activity_flow, program_name: "Resume Workshop", organization_address: "123 Main St", hours: 6)
      create(:work_program_activity, activity_flow: other_flow, program_name: "Other Workshop", organization_address: "456 Elm St", hours: 8)

      get :show

      expect(assigns(:community_service_activities)).to contain_exactly(visible_volunteering)
      expect(assigns(:work_program_activities)).to contain_exactly(visible_work_program)
      expect(response.body).to include("Scoped")
      expect(response.body).to include("Resume Workshop")
    end

    it "builds all_activities list with all activity types" do
      create(:volunteering_activity, activity_flow: activity_flow, organization_name: "Org A", hours: 1)
      create(:work_program_activity, activity_flow: activity_flow, program_name: "Program B", organization_address: "123 Main St", hours: 6)
      education_activity = create(:education_activity, activity_flow: activity_flow, status: :succeeded)
      create(:nsc_enrollment_term, education_activity: education_activity, school_name: "Test University")

      get :show

      all_activities = assigns(:all_activities)
      expect(all_activities.length).to eq(3)
      expect(all_activities.map { |a| a[:type] }).to contain_exactly(:community_service, :work_programs, :education)
    end

    it "excludes validated education activities with no enrollment terms from all_activities" do
      create(:education_activity, activity_flow: activity_flow, status: :no_enrollments)
      fully_self_attested_activity = create(
        :education_activity,
        :with_self_attested_term,
        activity_flow: activity_flow,
        school_name: "University of Illinois"
      )

      get :show

      education_activities = assigns(:all_activities).select { |activity| activity[:type] == :education }
      expect(education_activities.size).to eq(1)
      expect(education_activities.first[:activity]).to eq(fully_self_attested_activity)
    end

    it "renders community service organization details and monthly hours in the summary table" do
      activity_flow.update!(reporting_window_months: 2)

      activity = create(
        :volunteering_activity,
        activity_flow: activity_flow,
        organization_name: "Habitat for Humanity",
        street_address: "942 W Harlan Ave",
        city: "Gainesville",
        state: "Florida",
        zip_code: "32601",
        coordinator_name: "Donny Murphy",
        coordinator_email: "donny@habitat.com"
      )
      first_month = create(:volunteering_activity_month, volunteering_activity: activity, month: activity_flow.reporting_months.first, hours: 45)
      second_month = create(:volunteering_activity_month, volunteering_activity: activity, month: activity_flow.reporting_months.second, hours: 12)

      get :show

      expect(response.body).to include(activity.organization_name)
      expect(response.body).to include(activity.formatted_address)
      expect(response.body).to include(activity.coordinator_name)
      expect(response.body).to include(activity.coordinator_email)
      expect(response.body).to include(I18n.t("shared.not_applicable"))
      expect(response.body).to include(I18n.t("activities.summary.community_service.community_engagement_hours"))
      expect(response.body).to include(I18n.l(first_month.month, format: :month_year))
      expect(response.body).to include(I18n.l(second_month.month, format: :month_year))
      expect(response.body).to include(ActiveSupport::NumberHelper.number_to_rounded(first_month.hours, precision: 2, strip_insignificant_zeros: true))
      expect(response.body).to include(ActiveSupport::NumberHelper.number_to_rounded(second_month.hours, precision: 2, strip_insignificant_zeros: true))
    end

    it "renders work program details and monthly hours in the summary table" do
      activity_flow.update!(reporting_window_months: 2)

      activity = create(
        :work_program_activity,
        activity_flow: activity_flow,
        organization_name: "Habitat for Humanity",
        program_name: "Resume and Skills Program",
        street_address: "942 W Harlan Ave",
        city: "Gainesville",
        state: "Florida",
        zip_code: "32601",
        contact_name: "Donny Murphy",
        contact_email: "donny@habitat.com",
        contact_phone_number: "555-0100"
      )
      first_month = create(:work_program_activity_month, work_program_activity: activity, month: activity_flow.reporting_months.first, hours: 45)
      second_month = create(:work_program_activity_month, work_program_activity: activity, month: activity_flow.reporting_months.second, hours: 12)

      get :show

      expect(response.body).to include(activity.organization_name)
      expect(response.body).to include(activity.program_name)
      expect(response.body).to include(activity.formatted_address)
      expect(response.body).to include(activity.contact_name)
      expect(response.body).to include(activity.contact_email)
      expect(response.body).to include(activity.contact_phone_number)
      expect(response.body).to include(I18n.t("activities.summary.work_program.community_engagement_hours"))

      doc = Capybara.string(response.body)
      expect(doc).to have_css(
        "td[data-label='#{I18n.t("activities.summary.work_program.contact_phone")}']",
        text: activity.contact_phone_number
      )

      expect(response.body).to include(I18n.l(first_month.month, format: :month_year))
      expect(response.body).to include(I18n.l(second_month.month, format: :month_year))
      expect(response.body).to include(ActiveSupport::NumberHelper.number_to_rounded(first_month.hours, precision: 2, strip_insignificant_zeros: true))
      expect(response.body).to include(ActiveSupport::NumberHelper.number_to_rounded(second_month.hours, precision: 2, strip_insignificant_zeros: true))
    end

    context "with tokenized education details" do
      let(:activity_flow) { create(:activity_flow, activity_flow_invitation: create(:activity_flow_invitation)) }
      let(:status) { :half_time }
      let(:source) { :validated }
      let!(:education) { create(:education_activity, activity_flow: activity_flow, data_source: source, status: :succeeded, education_type: "college_or_university") }
      let!(:term) { create(:nsc_enrollment_term, education_activity: education, enrollment_status: status, credit_hours: 3.5) }
      let(:rendered) do
        get :show
        Capybara.string(response.body)
      end
      let(:details) { rendered.find("table", text: I18n.t("activities.summary.education.term_details")) }

      it "separates enrollment information from all term fields" do
        expect(rendered).to have_selector("h3", text: I18n.t("activities.summary.education.enrollment_details"), exact_text: true, normalize_ws: true)
        expect(rendered).to have_selector("h3", text: I18n.t("activities.summary.education.term_details"), exact_text: true)
        expect(details).to have_text(term.enrollment_status_display)
        expect(details).to have_text(I18n.t("activities.summary.education.term_credit_hours"))
        expect(details).to have_text(I18n.t("activities.summary.education.community_engagement_hours"))
      end

      context "with terms created out of chronological order" do
        before do
          term.update!(term_begin: Date.new(2026, 7, 1), term_end: Date.new(2026, 7, 31))
          create(:nsc_enrollment_term, education_activity: education,
            term_begin: Date.new(2026, 9, 1), term_end: Date.new(2026, 9, 30))
          create(:nsc_enrollment_term, education_activity: education,
            term_begin: Date.new(2026, 8, 1), term_end: Date.new(2026, 8, 31))
        end

        it "orders term rows from newest to oldest" do
          dates = details.all("th[data-label='#{I18n.t('activities.education.review.term')}']").map { |cell| cell.text.squish }

          expect(dates).to eq([
            "September 1, 2026 – September 30, 2026",
            "August 1, 2026 – August 31, 2026",
            "July 1, 2026 – July 31, 2026"
          ])
        end
      end

      context "with a non-enrolled status" do
        let(:status) { :withdrawn }

        it "renders the term and status with inapplicable hours marked N/A" do
          row = details.find("tbody tr", text: term.enrollment_status_display)
          expect(row).to have_selector("td[data-label='Credit hours']", exact_text: "N/A")
          expect(row).to have_selector("td[data-label='Community engagement hours']", exact_text: "N/A")
        end
      end

      context "with multiple statuses for the same school and term" do
        let(:status) { :leave_of_absence }

        before do
          term.update!(school_certified_on: Date.new(2026, 9, 3))
          create(:nsc_enrollment_term, education_activity: education, school_name: term.school_name,
            term_begin: term.term_begin, term_end: term.term_end,
            enrollment_status: :withdrawn, school_certified_on: Date.new(2026, 9, 2))
          create(:nsc_enrollment_term, education_activity: education, school_name: term.school_name,
            term_begin: term.term_begin, term_end: term.term_end,
            enrollment_status: :enrolled, school_certified_on: Date.new(2026, 9, 1))
        end

        it "shows each certified status in a separate term row" do
          label = I18n.t("components.enrollment_term_table_component.enrollment_status")
          statuses = details.all("td[data-label='#{label}']").map { |cell| cell.text.squish }

          expect(details).to have_selector("th[data-label='#{I18n.t('activities.education.review.term')}']", count: 3)
          expect(statuses).to eq([
            "Leave of absence (as of September 3, 2026)",
            "Withdrawn (as of September 2, 2026)",
            "Enrolled (as of September 1, 2026)"
          ])
          expect(rendered).to have_no_button("Enrollment status history")
        end

        context "after supplemental details were added" do
          let(:source) { :partially_self_attested }

          it "also keeps all three status rows together" do
            expect(details).to have_selector("td[data-label='#{I18n.t('components.enrollment_term_table_component.enrollment_status')}']", count: 3)
            expect(details).to have_text(I18n.t("activities.summary.education.credit_hours_self_attested"))
            expect(details).to have_selector("td[data-label='#{I18n.t('activities.summary.education.credit_hours_self_attested')}']", text: "0", exact_text: true, count: 3)
          end
        end
      end

      context "with partially self-attested credit hours" do
        let(:source) { :partially_self_attested }
        let(:status) { :less_than_half_time }
        let(:school_table) { rendered.find("table", text: I18n.t("components.enrollment_term_table_component.student_name_label")) }

        it "shows fractional credits and engagement hours only in the term table" do
          expect(details).to have_no_text(term.school_name)
          expect(details).to have_selector("td", text: "3.5", exact_text: true)
          expect(details).to have_selector("td", text: "45.5", exact_text: true)
          expect(school_table).to have_no_text(term.enrollment_status_display)
        end

        context "with an earlier Enrolled certification for the same term" do
          before do
            term.update!(school_certified_on: term.term_begin + 1.day)
            create(:nsc_enrollment_term, :enrolled, education_activity: education, school_name: term.school_name,
              term_begin: term.term_begin, term_end: term.term_end, school_certified_on: term.term_begin,
              supplemental_enrollment_status: "unknown", credit_hours: 3)
          end

          it "includes the earlier certification's reported credits and engagement hours on Review and Submit" do
            row = details.find("tbody tr", text: "Enrolled")
            expect(row).to have_selector("td[data-label='Credit hours (self-attested)']", exact_text: "3")
            expect(row).to have_selector("td[data-label='Community engagement hours']", exact_text: "39")
          end
        end

        context "with two schools in the same term" do
          let(:first_table) { details.find("tbody tr", text: term.school_name.titlecase) }
          let(:second_table) { details.find("tbody tr", text: "Other College") }

          before do
            create(:nsc_enrollment_term, :less_than_half_time, education_activity: education,
              school_name: "Other College", term_begin: term.term_begin, term_end: term.term_end, credit_hours: 2)
          end

          it "associates each school's status and hours with its term row" do
            expect(first_table).to have_selector("td", text: "3.5", exact_text: true)
            expect(first_table).to have_selector("td", text: "45.5", exact_text: true)
            expect(second_table).to have_selector("td", text: "2", exact_text: true)
            expect(second_table).to have_selector("td", text: "26", exact_text: true)
          end
        end

        context "with Y status" do
          let(:status) { :enrolled }

          it "shows the certified Enrolled label and includes the term fields" do
            expect(details).to have_text(I18n.t("activities.submit.pdf.enrolled"))
            expect(details).to have_selector("td", text: "3.5", exact_text: true)
          end
        end
      end
    end

    context "with tokenized supplemental education details" do
      let(:activity_flow) { create(:activity_flow, activity_flow_invitation: create(:activity_flow_invitation), education_activities_count: 0) }
      let(:nsc_status) { :enrolled }
      let(:supplemental_status) { "less_than_half_time" }
      let(:certified_on) { Date.new(2026, 9, 15) }
      let!(:education) { create(:education_activity, activity_flow: activity_flow, data_source: :partially_self_attested, status: :succeeded) }
      let!(:term) do
        create(:nsc_enrollment_term, education_activity: education, enrollment_status: nsc_status,
          supplemental_enrollment_status: supplemental_status, school_certified_on: certified_on, credit_hours: 3.5)
      end
      let(:document) { Capybara.string(response.body) }
      let(:status_label) { I18n.t("components.enrollment_term_table_component.enrollment_status") }
      let(:self_attested_status_label) { I18n.t("activities.summary.education.enrollment_status_self_attested") }
      let(:credit_hours_label) { I18n.t("activities.summary.education.credit_hours_self_attested") }
      let(:details) { document.find("table", text: I18n.t("activities.summary.education.term_details")) }

      before { get :show }

      it "separates the certified status from self-attested status and credits" do
        school_table = document.find("table", text: I18n.t("components.enrollment_term_table_component.student_name_label"))
        expect(school_table).to have_no_text(status_label)
        expect(details).to have_text(I18n.t("components.enrollment_term_table_component.status_as_of_date",
          status: I18n.t("activities.submit.pdf.enrolled"), date: I18n.l(certified_on, format: :long)))
        expect(details).to have_selector("em", exact_text: "(as of September 15, 2026)")
        expect(details).to have_selector("td[data-label='#{self_attested_status_label}']", text: term.supplemental_enrollment_status_display)
        expect(details).to have_selector("td[data-label='#{credit_hours_label}']", text: "3.5", exact_text: true)
      end

      context "without a certification date" do
        let(:certified_on) { nil }

        it "shows Enrolled without an empty date" do
          expect(details).to have_selector("td[data-label='#{status_label}']", text: I18n.t("activities.submit.pdf.enrolled"), exact_text: true, normalize_ws: true)
        end
      end

      context "with an NSC-reported less-than-half-time status" do
        let(:nsc_status) { :less_than_half_time }
        let(:supplemental_status) { nil }

        it "labels only the manually entered credits as self-attested" do
          expect(details).to have_no_text(self_attested_status_label)
          expect(details).to have_text(term.enrollment_status_display)
          expect(details).to have_selector("td[data-label='#{credit_hours_label}']", text: "3.5", exact_text: true)
        end
      end
    end

    context "with a self-attested education term" do
      let(:enrollment_status) { "less_than_half_time" }
      let(:credit_hours) { 3.5 }
      let(:education_activity) do
        create(:education_activity, :with_self_attested_term, activity_flow: activity_flow,
          school_name: "University of Illinois", education_type: "high_school_ged",
          street_address: "601 E John St", city: "Champaign", state: "IL",
          contact_name: "Dr. Smith", contact_title: "Registrar", contact_email: "registrar@example.edu",
          contact_phone_number: "2175550100", self_attested_enrollment_status: enrollment_status, credit_hours: credit_hours)
      end
      let(:rendered) { Capybara.string(response.body) }
      let(:term_table) { rendered.find("table", text: I18n.t("activities.summary.education.term_details")) }

      before do
        activity_flow.update!(reporting_window_months: 2)
        education_activity
        get :show
      end

      it "renders the education type as the first row" do
        school_table = rendered.all("table").first
        expect(school_table).to have_selector("tbody tr:first-child", text: "#{I18n.t('activities.summary.education.type')} #{education_activity.education_type_display}", normalize_ws: true)
      end

      it "renders school information and the term details heading" do
        expect(rendered).to have_selector("tr", text: "#{I18n.t('activities.summary.education.school_name')} #{education_activity.school_name}", normalize_ws: true)
        expect(rendered).to have_selector("tr", text: "#{I18n.t('activities.summary.education.address')} #{education_activity.formatted_address}", normalize_ws: true)
        expect(rendered).to have_selector("h3", text: I18n.t("activities.summary.education.enrollment_details"))
        expect(rendered).to have_selector("h3", text: I18n.t("activities.summary.education.term_details"))
      end

      it "renders the school official's name and title" do
        expect(rendered).to have_selector("tr", text: "#{I18n.t('activities.summary.education.contact_name')} #{education_activity.contact_name}", normalize_ws: true)
        expect(rendered).to have_selector("tr", text: "#{I18n.t('activities.summary.education.contact_title')} #{education_activity.contact_title}", normalize_ws: true)
      end

      it "renders the school official's email and school phone number" do
        phone_number = ActiveSupport::NumberHelper.number_to_phone(education_activity.contact_phone_number, area_code: true)
        expect(rendered).to have_selector("tr", text: "#{I18n.t('activities.summary.education.contact_email')} #{education_activity.contact_email}", normalize_ws: true)
        expect(rendered).to have_selector("tr", text: "#{I18n.t('activities.summary.education.contact_phone')} #{phone_number}", normalize_ws: true)
      end

      it "renders enrollment status and term dates" do
        expect(term_table).to have_text(education_activity.self_attested_enrollment_status_display)
        expect(term_table).to have_text(I18n.l(education_activity.self_attested_term_start, format: :long))
        expect(term_table).to have_text(I18n.l(education_activity.self_attested_term_end, format: :long))
      end

      it "renders fractional credits and community engagement hours" do
        expect(term_table).to have_selector("td[data-label='#{I18n.t('activities.summary.education.term_credit_hours')}']", text: "3.5", exact_text: true)
        expect(term_table).to have_selector("td[data-label='#{I18n.t('activities.summary.education.community_engagement_hours')}']", text: "45.5", exact_text: true)
      end

      context "with full-time enrollment" do
        let(:enrollment_status) { "full_time" }
        let(:credit_hours) { nil }

        it "marks credit hours as not applicable" do
          expect(term_table).to have_text(education_activity.self_attested_enrollment_status_display)
          expect(term_table).to have_selector("td[data-label='#{I18n.t('activities.summary.education.term_credit_hours')}']", text: I18n.t("shared.not_applicable"), exact_text: true)
        end
      end
    end

    it "renders partially self-attested education in one table with saved term credit hours and community engagement hours" do
      activity = create(
        :education_activity,
        activity_flow: activity_flow,
        data_source: :partially_self_attested,
        education_type: "trade_or_technical",
        status: :succeeded
      )
      create(
        :nsc_enrollment_term,
        :less_than_half_time,
        education_activity: activity,
        first_name: "Ada",
        middle_name: "B",
        last_name: "Lovelace",
        school_name: "River College",
        credit_hours: 9
      )

      get :show
      expect(Capybara.string(response.body).all("table").find { |table| table.has_text?(I18n.t("shared.table_headers.education_information")) }.all("tbody tr").first).to have_text("#{I18n.t("activities.summary.education.type")} #{I18n.t("activities.education.types.trade_or_technical")}", normalize_ws: true)

      doc = Capybara.string(response.body)
      expect(doc).to have_selector("table", count: 2) # contact info table + monthly details table
      expect(response.body).to include("Ada B Lovelace")
      expect(response.body).to include("River College")
      expect(response.body).to include(I18n.t("components.enrollment_term_table_component.status.less_than_half_time"))

      monthly_detail_rows = doc.all("table").last.all("tbody tr")
      expect(monthly_detail_rows.size).to eq(1)
      monthly_detail_cells = monthly_detail_rows.first.all("th, td").map { |cell| cell.text.strip }
      expect(monthly_detail_cells).to include("9")
      expect(monthly_detail_cells.last).to eq("117")
    end

    it "renders multiple less-than-half-time enrollments from the same school in one collapsed table" do
      activity = create(
        :education_activity,
        activity_flow: activity_flow,
        data_source: :partially_self_attested,
        status: :succeeded
      )
      create(
        :nsc_enrollment_term,
        :less_than_half_time,
        education_activity: activity,
        school_name: "River College",
        term_begin: Date.new(2026, 1, 1),
        term_end: Date.new(2026, 1, 31),
        credit_hours: 3
      )
      create(
        :nsc_enrollment_term,
        :less_than_half_time,
        education_activity: activity,
        school_name: "River College",
        term_begin: Date.new(2026, 2, 1),
        term_end: Date.new(2026, 2, 28),
        credit_hours: 6
      )

      get :show

      doc = Capybara.string(response.body)
      expect(doc).to have_selector("table", count: 2) # contact info table + monthly details table

      contact_info_rows = doc.all("table").first.all("tbody tr")
      expect(contact_info_rows.filter_map { |row|
        row if row.first("th")&.text&.strip == I18n.t("components.enrollment_term_table_component.school_or_program")
      }.size).to eq(1)
      expect(contact_info_rows.map(&:text).grep(/River College/).size).to eq(1)
      expect(contact_info_rows.filter_map { |row|
        row if row.first("th")&.text&.strip == I18n.t("components.enrollment_term_table_component.enrollment_term")
      }.size).to eq(0)
      expect(contact_info_rows.filter_map { |row|
        row if row.first("th")&.text&.strip == I18n.t("components.enrollment_term_table_component.enrollment_status")
      }.size).to eq(0)

      monthly_details_headers = doc.all("table").last.all("thead th").map { |cell| cell.text.strip }
      expect(monthly_details_headers).to include(I18n.t("components.enrollment_term_table_component.enrollment_status"))
      expect(monthly_details_headers).to include(I18n.t("activities.summary.education.term_credit_hours"))
      expect(monthly_details_headers).to include(I18n.t("activities.summary.education.community_engagement_hours"))

      monthly_detail_rows = doc.all("table").last.all("tbody tr")
      expect(monthly_detail_rows.map { |row| row.all("th, td")[-2].text.strip }).to eq(%w[6 3])
      expect(monthly_detail_rows.map { |row| row.all("th, td").last.text.strip }).to eq(%w[78 39])
    end

    it "renders multiple less-than-half-time enrollments from different schools in one table" do
      activity = create(
        :education_activity,
        activity_flow: activity_flow,
        data_source: :partially_self_attested
      )
      create(
        :nsc_enrollment_term,
        :less_than_half_time,
        education_activity: activity,
        school_name: "River College",
        credit_hours: 3
      )
      create(
        :nsc_enrollment_term,
        :less_than_half_time,
        education_activity: activity,
        school_name: "Lake Tech",
        credit_hours: 6
      )

      get :show

      doc = Capybara.string(response.body)
      expect(doc).to have_selector("table", count: 2) # contact info table + monthly details table
      expect(response.body).to include("River College")
      expect(response.body).to include("Lake Tech")

      contact_info_rows = doc.all("table").first.all("tbody tr")
      expect(contact_info_rows.filter_map { |row|
        row if row.first("th")&.text&.strip == I18n.t("components.enrollment_term_table_component.school_or_program")
      }.size).to eq(2)

      monthly_detail_rows = doc.all("table").last.all("tbody tr")
      expect(monthly_detail_rows.map { |row| row.all("th, td")[-2].text.strip }).to contain_exactly("3", "6")
      expect(monthly_detail_rows.map { |row| row.all("th, td").last.text.strip }).to contain_exactly("39", "78")
    end

    it "renders mixed overlapping statuses and includes all enrollments in the summary" do
      half_time_school_name = "Pine Valley College"
      less_than_half_time_school_name = "Riverside Community College"
      activity = create(
        :education_activity,
        activity_flow: activity_flow,
        data_source: :validated,
        education_type: "college_or_university",
        status: :succeeded
      )
      first_month = activity_flow.reporting_months.first
      second_month = activity_flow.reporting_months.second
      create(
        :nsc_enrollment_term,
        education_activity: activity,
        school_name: half_time_school_name,
        enrollment_status: :half_time,
        term_begin: first_month,
        term_end: second_month.end_of_month
      )
      create(
        :nsc_enrollment_term,
        :less_than_half_time,
        education_activity: activity,
        school_name: less_than_half_time_school_name,
        term_begin: first_month,
        term_end: second_month.end_of_month,
        credit_hours: 0
      )

      get :show
      doc = Capybara.string(response.body)

      education_info_tables = doc.all("table").select { |table| table.has_text?(I18n.t("shared.table_headers.education_information")) }
      expect(education_info_tables.size).to eq(2)
      expect(education_info_tables.first.all("tbody tr").first).to have_text(I18n.t("activities.summary.education.type"), normalize_ws: true)

      expect(response.body).to include(half_time_school_name)
      expect(response.body).to include(less_than_half_time_school_name)
      expect(response.body).to include(I18n.t("components.enrollment_term_table_component.status.half_time"))
      expect(response.body).to include(I18n.t("components.enrollment_term_table_component.status.less_than_half_time"))
    end

    it "renders multiple enrollment statuses with their certification dates for the same school and term" do
      school_name = "Harborview College"
      activity = create(
        :education_activity,
        activity_flow: activity_flow,
        data_source: :validated,
        status: :succeeded
      )
      first_month = activity_flow.reporting_months.first
      second_month = activity_flow.reporting_months.second
      earlier_certified_on = first_month.beginning_of_month
      later_certified_on = second_month.beginning_of_month
      create(
        :nsc_enrollment_term,
        :full_time,
        education_activity: activity,
        school_name: school_name,
        term_begin: first_month,
        term_end: second_month.end_of_month,
        school_certified_on: earlier_certified_on
      )
      create(
        :nsc_enrollment_term,
        :less_than_half_time,
        education_activity: activity,
        school_name: school_name,
        term_begin: first_month,
        term_end: second_month.end_of_month,
        school_certified_on: later_certified_on,
        credit_hours: 2
      )

      get :show
      doc = Capybara.string(response.body)

      enrollment_table = doc.all("table").find { |table| table.has_text?(I18n.t("activities.summary.education.term_details")) }
      term_row = enrollment_table.all("tbody tr").first

      expect(term_row).to have_text(I18n.t("components.enrollment_term_table_component.status.full_time"), normalize_ws: true)
      expect(term_row).to have_text(I18n.t("components.enrollment_term_table_component.status.less_than_half_time"), normalize_ws: true)
      expect(term_row).to have_text(I18n.l(earlier_certified_on, format: :long), normalize_ws: true)
      expect(term_row).to have_text(I18n.l(later_certified_on, format: :long), normalize_ws: true)
    end

    context "with self-attested employment activities" do
      context "when the applicant selects unpaid work" do
        let(:work) { create(:employment_activity, activity_flow: activity_flow, compensation_type: :unpaid_or_in_kind) }
        let(:activity_heading) { I18n.t("activities.summary.activity_header_numbered", number: 1, type: I18n.t("activities.employment.unpaid_title")) }
        let(:section_heading) { I18n.t("activities.summary.self_attested_employment_table.unpaid_work_details") }
        let(:column_heading) { I18n.t("activities.employment.review.unpaid_or_in_kind.work_information") }
        let(:contact_labels) do
          I18n.t(%w[
            unpaid_or_in_kind.who_you_worked_for
            address
            unpaid_or_in_kind.work_contact_name
            unpaid_or_in_kind.work_contact_email
            unpaid_or_in_kind.work_contact_phone
          ], scope: "activities.employment.review")
        end

        before do
          create(:volunteering_activity, activity_flow: activity_flow, created_at: work.created_at + 1.minute)
          get :show
        end

        it "identifies the unpaid work activity and labels its contact details" do
          review = Capybara.string(response.body)
          expect(review).to have_selector("h2", exact_text: activity_heading, normalize_ws: true)
          expect(review).to have_selector("h3", exact_text: section_heading, normalize_ws: true)
          contacts = review.find(:table, column_heading)
          expect(contacts).to have_selector("thead th:first-child", exact_text: column_heading, normalize_ws: true)
          expect(contacts.all("tbody th").map { |cell| cell.text.squish }).to eq(contact_labels)
        end
      end

      it "includes self-attested employment in all_activities list" do
        employment_activity = create(
          :employment_activity, activity_flow: activity_flow)
        create(
          :employment_activity_month,
          employment_activity: employment_activity,
          month: activity_flow.reporting_months.first.beginning_of_month,
          hours: 40,
          gross_income: 500
        )

        get :show

        all_activities = assigns(:all_activities)
        income_activity = all_activities.find { |a| a[:type] == :employment && a[:employment_activity].present? }
        expect(income_activity).to be_present
        expect(income_activity[:employment_activity]).to eq(employment_activity)
      end

      it "omits gross income for unpaid or in-kind employment" do
        employment_activity = create(
          :employment_activity,
          activity_flow: activity_flow,
          employer_name: "Example Nonprofit",
          compensation_type: :unpaid_or_in_kind
        )
        create(
          :employment_activity_month,
          employment_activity: employment_activity,
          month: activity_flow.reporting_months.first.beginning_of_month,
          hours: 40,
          gross_income: 0
        )

        get :show

        expect(response.body).to include(employment_activity.employer_name)
        expect(response.body).not_to include(I18n.t("activities.summary.employment.gross_income"))
      end

      it "renders self-attested employment details and monthly values in the summary table" do
        employment_activity = create(
          :employment_activity,
          activity_flow: activity_flow,
          employer_name: "Gainesville Wrecking",
          street_address: "942 W Harlan Ave",
          city: "Gainesville",
          state: "FL",
          zip_code: "32601",
          contact_name: "Donny Spears",
          contact_email: "donny@gainesvillewrecking.com",
          contact_phone_number: "(415) 344-8009"
        )
        activity_month = create(
          :employment_activity_month,
          employment_activity: employment_activity,
          month: activity_flow.reporting_months.first.beginning_of_month,
          hours: 40,
          gross_income: 500
        )

        get :show

        expect(response.body).to include(employment_activity.employer_name)
        expect(response.body).to include(employment_activity.formatted_address)
        expect(response.body).to include(employment_activity.contact_name)
        expect(response.body).to include(employment_activity.contact_email)
        expect(response.body).to include(employment_activity.contact_phone_number)
        expect(response.body).to include(I18n.t("activities.summary.employment.contact_phone"))
        expect(response.body).to include(I18n.t("activities.summary.employment.community_engagement_hours"))
        expect(response.body).to include(I18n.l(activity_month.month, format: :month_year))
        expect(response.body).to include(ActionController::Base.helpers.number_to_currency(activity_month.gross_income))
        expect(response.body).to include(ActiveSupport::NumberHelper.number_to_rounded(activity_month.hours, precision: 2, strip_insignificant_zeros: true))
      end
    end

    context "with payroll accounts" do
      it "includes synced payroll accounts in all_activities list" do
        payroll_account = create(:payroll_account, :pinwheel_fully_synced, flow: activity_flow)
        create(:activity_flow_employment_summary, activity_flow: activity_flow, payroll_account: payroll_account)
        activity_flow.reporting_months.each do |month|
          create(:activity_flow_monthly_summary, activity_flow: activity_flow, payroll_account: payroll_account, month: month.beginning_of_month)
        end

        get :show

        all_activities = assigns(:all_activities)
        income_activity = all_activities.find { |a| a[:type] == :employment }
        expect(income_activity).to be_present
        expect(income_activity[:payroll_account]).to eq(payroll_account)
      end

      it "excludes unsynced payroll accounts from all_activities list" do
        create(:payroll_account, flow: activity_flow, synchronization_status: :in_progress)

        get :show

        all_activities = assigns(:all_activities)
        income_activity = all_activities.find { |a| a[:type] == :employment }
        expect(income_activity).to be_nil
      end

      it "renders persisted income summaries in the response" do
        payroll_account = create(:payroll_account, :pinwheel_fully_synced, flow: activity_flow, aggregator_account_id: "acct-123")
        create(
          :activity_flow_employment_summary,
          activity_flow: activity_flow,
          payroll_account: payroll_account,
          employer_name: "Acme Employer",
          employment_type: "w2",
          employer_phone_number: "6045551234",
          employer_address: "123 Main St",
          employment_status: "employed",
          employment_start_date: Date.new(2024, 1, 15)
        )
        latest_month = activity_flow.reporting_months.max
        activity_flow.reporting_months.each do |month|
          create(
            :activity_flow_monthly_summary,
            activity_flow: activity_flow,
            payroll_account: payroll_account,
            month: month.beginning_of_month,
            total_w2_hours: (month == latest_month ? 40.0 : 0.0),
            accrued_gross_earnings_cents: (month == latest_month ? 123_45 : 0),
            paychecks_count: (month == latest_month ? 2 : 0)
          )
        end

        get :show

        page = Capybara.string(response.body)
        expect(page).to have_text("Acme Employer")
        expect(page).to have_text(I18n.t("activities.summary.employment.employer_name"))
        expect(page).to have_text(I18n.t("shared.table_headers.employer_information"))
        expect(page).to have_text(I18n.t("activities.summary.monthly_details"))
        expect(page).to have_text(I18n.t("cbv.summaries.show.phone_number"))
        expect(page).to have_text(I18n.t("cbv.submits.show.pdf.client.address"))
        expect(page).to have_text("604-555-1234")
        expect(page).to have_text("123 Main St")
        expect(page).to have_text("Employed")
        expect(page).to have_text("January 15, 2024")
        expect(page).to have_text("$123.45")
        expect(page).to have_text(I18n.t("components.report.monthly_summary_table.activity.community_engagement_hours"))
      end

      it "renders Argyle employer details in the response" do
        payroll_account = create(:payroll_account, :argyle_fully_synced, flow: activity_flow, aggregator_account_id: "argyle-acct-123")
        payroll_account.activity_flow_employment_summaries.first.update!(
          employer_name: "Argyle Employer",
          employment_type: "w2",
          employer_address: "202 Westlake Ave N, Seattle, WA 98109",
          employment_status: "employed",
          employment_start_date: Date.new(2024, 2, 1)
        )
        latest_month = activity_flow.reporting_months.max
        activity_flow.reporting_months.each do |month|
          create(
            :activity_flow_monthly_summary,
            activity_flow: activity_flow,
            payroll_account: payroll_account,
            month: month.beginning_of_month,
            total_w2_hours: (month == latest_month ? 18.5 : 0.0),
            accrued_gross_earnings_cents: (month == latest_month ? 400_00 : 0),
            paychecks_count: (month == latest_month ? 1 : 0)
          )
        end

        get :show

        page = Capybara.string(response.body)
        expect(page).to have_text("Argyle Employer")
        expect(page).to have_text("202 Westlake Ave N, Seattle, WA 98109")
        expect(page).to have_text("Employed")
        expect(page).to have_text("February 1, 2024")
        expect(page).to have_text("18.5")
      end

      it "renders successfully when no summaries are persisted" do
        create(:payroll_account, :pinwheel_fully_synced, flow: activity_flow, aggregator_account_id: "acct-123")
        allow(AggregatorReportFetcher).to receive(:new).with(activity_flow).and_return(double(report: nil))

        get :show

        expect(response).to have_http_status(:ok)
      end
    end

    it "renders both self-attested and synced payroll employment when both are present" do
      payroll_account = create(:payroll_account, :pinwheel_fully_synced, flow: activity_flow, aggregator_account_id: "acct-123")
      create(:activity_flow_employment_summary, activity_flow: activity_flow, payroll_account: payroll_account, employer_name: "Validated Employer", employment_type: "w2")
      latest_month = activity_flow.reporting_months.max
      activity_flow.reporting_months.each do |month|
        create(
          :activity_flow_monthly_summary,
          activity_flow: activity_flow,
          payroll_account: payroll_account,
          month: month.beginning_of_month,
          total_w2_hours: (month == latest_month ? 35.0 : 0.0),
          accrued_gross_earnings_cents: (month == latest_month ? 222_22 : 0),
          paychecks_count: (month == latest_month ? 2 : 0)
        )
      end

      self_attested = create(
        :employment_activity,
        activity_flow: activity_flow,
        employer_name: "Self Attested Employer"
      )
      create(
        :employment_activity_month,
        employment_activity: self_attested,
        month: activity_flow.reporting_months.first.beginning_of_month,
        hours: 25,
        gross_income: 450
      )

      get :show

      expect(response.body).to include("Validated Employer")
      expect(response.body).to include("Self Attested Employer")

      employment_entries = assigns(:all_activities).select { |entry| entry[:type] == :employment }
      expect(employment_entries).to include(hash_including(payroll_account: payroll_account))
      expect(employment_entries).to include(hash_including(employment_activity: self_attested))
    end

    it "renders the legal agreement checkbox" do
      get :show

      expect(response.body).to include(I18n.t("activities.summary.legal_agreement"))
    end

    it "renders the submit button with agency name" do
      get :show

      expect(response.body).to include("Submit to")
    end

    it "renders a back link to the activity hub without prefetching" do
      get :show

      expect(Capybara.string(response.body)).to have_selector(
        "a.back-nav__link[href='#{activities_flow_root_path}'][data-turbo-prefetch='false']",
        text: I18n.t("activities.activity_header_component.back")
      )
    end

    it "keeps an added-activity flash for the hub back link" do
      session["flash"] = { "discard" => [], "flashes" => { "activity_added" => "education" } }

      get :show

      expect(session.dig("flash", "flashes", "activity_added")).to eq("education")
    end

    context "with previously uploaded documents across activity types" do
      before do
        Rails.application.config.active_storage.service = :local
      end

      it "renders each activity's uploaded documents, read-only, without edit links" do
        volunteering = create(:volunteering_activity, activity_flow: activity_flow, organization_name: "Food Bank", hours: 1)
        volunteering.document_uploads.attach(
          io: StringIO.new("%PDF-1.4"),
          filename: "volunteer-hours.pdf",
          content_type: "application/pdf"
        )

        work_program = create(:work_program_activity, activity_flow: activity_flow, program_name: "Workshop", hours: 6)
        work_program.document_uploads.attach(
          io: StringIO.new("%PDF-1.4"),
          filename: "training-cert.pdf",
          content_type: "application/pdf"
        )

        education = create(
          :education_activity,
          :with_self_attested_term,
          activity_flow: activity_flow,
          school_name: "University"
        )
        education.document_uploads.attach(
          io: StringIO.new("%PDF-1.4"),
          filename: "transcript.pdf",
          content_type: "application/pdf"
        )

        employment = create(:employment_activity, activity_flow: activity_flow)
        create(
          :employment_activity_month,
          employment_activity: employment,
          month: activity_flow.reporting_months.first.beginning_of_month,
          hours: 40,
          gross_income: 500
        )
        employment.document_uploads.attach(
          io: StringIO.new("%PDF-1.4"),
          filename: "paystub.pdf",
          content_type: "application/pdf"
        )

        get :show

        expect(response.body).to include("volunteer-hours.pdf")
        expect(response.body).to include("training-cert.pdf")
        expect(response.body).to include("transcript.pdf")
        expect(response.body).to include("paystub.pdf")
        expect(response.body).not_to include(I18n.t("activities.document_uploads.remove_file"))
        expect(response.body).not_to include(new_activities_flow_income_employment_document_upload_path(employment_id: employment))
        expect(response.body).not_to include(new_activities_flow_community_service_document_upload_path(community_service_id: volunteering))
        expect(response.body).not_to include(new_activities_flow_work_program_document_upload_path(work_program_id: work_program))
        expect(response.body).not_to include(new_activities_flow_education_document_upload_path(education_id: education))
      end
    end

    it "marks the back link to track ActivityBackClicked" do
      get :show
      rendered = Capybara.string(response.body)

      expect(rendered).to have_css(
        ".back-nav[data-controller='activity-flow-header']" \
        "[data-activity-flow-header-track-event-prefix-value='Activity'] " \
        "a[data-activity-flow-header-target='backButton']"
      )
    end
  end

  describe "PATCH #update" do
    before do
      create(:employment_activity, activity_flow: activity_flow)
    end

    context "when the report was completed in another tab" do
      let(:completed_at) { 1.minute.ago.change(usec: 0) }

      before { activity_flow.update!(completed_at: completed_at, confirmation_code: test_confirmation_code) }

      it "keeps the submitted report unchanged without queueing it again" do
        expect {
          patch :update, params: { activity_flow: { consent_to_submit: "1" } }
        }.not_to have_enqueued_job(ActivityFlowTransmitterJob)

        expect(activity_flow.reload).to have_attributes(completed_at: completed_at, confirmation_code: test_confirmation_code)
        expect(response).to redirect_to(activities_flow_success_path)
      end
    end

    context "when no activities have been added" do
      let(:empty_flow) do
        create(:activity_flow, volunteering_activities_count: 0, work_program_activities_count: 0, education_activities_count: 0)
      end

      before do
        session[:flow_id] = empty_flow.id
        session[:flow_type] = :activity
      end

      it "redirects to the hub instead of completing submission" do
        patch :update, params: { activity_flow: { consent_to_submit: "1" } }

        expect(response).to redirect_to(activities_flow_root_path)
        expect(flash[:slim_alert][:message]).to eq(I18n.t("activities.summary.no_activities_added"))
      end

      it "does not mark the flow as completed" do
        patch :update, params: { activity_flow: { consent_to_submit: "1" } }

        expect(empty_flow.reload.completed_at).to be_nil
      end
    end

    it "marks the flow as completed and redirects to success" do
      expect {
        patch :update, params: { activity_flow: { consent_to_submit: "1" } }
      }.to change { activity_flow.reload.completed_at }.from(nil)

      expect(response).to redirect_to(activities_flow_success_path)
    end

    it "returns household member flows to the household member list" do
      member = create(:household_member)
      activity_flow.update!(activity_flow_invitation: member.activity_flow_invitation)

      expect {
        patch :update, params: { activity_flow: { consent_to_submit: "1" } }
      }.to change { activity_flow.reload.completed_at }.from(nil)

      expect(response).to redirect_to(household_start_path(token: member.household.auth_token))
    end

    it "re-renders summary with an inline consent error and keeps activity table content" do
      create(
        :volunteering_activity,
        activity_flow: activity_flow,
        organization_name: "Helping Hands"
      )

      patch :update

      expect(activity_flow.reload.completed_at).to be_nil
      expect(response).to have_http_status(:unprocessable_content)
      rendered = Capybara.string(response.body)
      expect(rendered).to have_selector(".usa-checkbox > .usa-error-message", text: I18n.t("activities.submit.consent_required"))
      expect(rendered).to have_selector("#activity_flow_consent_to_submit[aria-invalid='true'][aria-describedby='activity_flow_consent_to_submit_error']")
      expect(rendered).to have_no_selector(".usa-alert--error")
      expect(rendered).to have_text("Helping Hands")
      expect(rendered).to have_selector("h2", text: I18n.t("activities.summary.legal_agreement"))
      expect(rendered).to have_no_selector("[data-error-summary-defer-focus-value='true']")
    end

    context "with a tokenized consent error" do
      let(:invitation) { create(:activity_flow_invitation, cbv_applicant: activity_flow.cbv_applicant) }

      before do
        activity_flow.update!(activity_flow_invitation: invitation)
        patch :update
      end

      it "opts the CE consent form into deferred focus" do
        expect(Capybara.string(response.body)).to have_selector("form[data-controller='error-summary'][data-error-summary-defer-focus-value='true'] #activity_flow_consent_to_submit[aria-invalid='true']")
      end

      context "for Employment" do
        let(:activity_flow) { create(:activity_flow, employment_focused: true) }

        it "opts the Employment consent form into deferred focus" do
          expect(response).to render_template("activities/activities/employment_focused_review")
          expect(Capybara.string(response.body)).to have_selector("form[data-controller='error-summary'][data-error-summary-defer-focus-value='true'] #activity_flow_consent_to_submit[aria-invalid='true']")
        end
      end
    end

    it "keeps an added-activity flash when consent is missing" do
      session["flash"] = { "discard" => [], "flashes" => { "activity_added" => "education" } }

      patch :update

      expect(response).to have_http_status(:unprocessable_content)
      expect(session.dig("flash", "flashes", "activity_added")).to eq("education")
    end

    context "when the flow is employment-focused" do
      let(:activity_flow) do
        create(
          :activity_flow,
          employment_focused: true,
          volunteering_activities_count: 0,
          work_program_activities_count: 0,
          education_activities_count: 0
        )
      end

      before do
        create(:employment_activity, activity_flow: activity_flow, employer_name: "Gainesville Wrecking")
      end

      it "re-renders the employment-focused review page instead of the generic summary when consent is missing" do
        patch :update

        expect(activity_flow.reload.completed_at).to be_nil
        expect(response).to have_http_status(:unprocessable_content)
        expect(response).to render_template("activities/activities/employment_focused_review")
        rendered = Capybara.string(response.body)
        expect(rendered).to have_selector(".usa-checkbox > .usa-error-message", text: I18n.t("activities.submit.consent_required"))
        expect(rendered).to have_selector("#activity_flow_consent_to_submit[aria-invalid='true'][aria-describedby='activity_flow_consent_to_submit_error']")
        expect(rendered).to have_no_selector(".usa-alert--error")
        expect(rendered).to have_no_selector("[data-error-summary-defer-focus-value='true']")
        expect(rendered).to have_text("Gainesville Wrecking")
        expect(rendered).to have_selector("h1", text: I18n.t("activities.activities.employment_focused_review.header"))
      end
    end

    it "generates a confirmation code" do
      expect(activity_flow.confirmation_code).to be_nil

      patch :update, params: { activity_flow: { consent_to_submit: "1" } }

      expect(activity_flow.reload.confirmation_code).to be_present
      expect(activity_flow.confirmation_code).to start_with(activity_flow.cbv_applicant.client_agency_id.upcase)
    end

    it "formats the agency name in the confirmation code" do
      activity_flow.cbv_applicant.update!(client_agency_id: "la_ldh")
      expect(activity_flow.confirmation_code).to be_nil

      patch :update, params: { activity_flow: { consent_to_submit: "1" } }

      expect(activity_flow.reload.confirmation_code).to start_with(activity_flow.cbv_applicant.client_agency_id.gsub("_", "").upcase)
    end

    it "does not overwrite an existing confirmation code" do
      activity_flow.update(confirmation_code: test_confirmation_code)

      patch :update, params: { activity_flow: { consent_to_submit: "1" } }

      expect(activity_flow.reload.confirmation_code).to eq(test_confirmation_code)
    end

    context "for tokenized flows" do
      context "when the agency disallows invitation reuse" do
        let(:invitation) do
          create(:activity_flow_invitation, cbv_applicant: activity_flow.cbv_applicant, client_agency_id: "sandbox")
        end

        before do
          allow(Rails.application.config.client_agencies["sandbox"])
            .to receive(:allow_activity_invitation_reuse).and_return(false)
          activity_flow.update!(activity_flow_invitation: invitation)
        end

        it "consumes the invitation when the finalized report is queued, before delivery" do
          expect {
            patch :update, params: { activity_flow: { consent_to_submit: "1" } }
          }.to have_enqueued_job(ActivityFlowTransmitterJob).with(activity_flow.id)

          expect(invitation).to be_used
          expect(activity_flow.reload).to have_attributes(completed_at: be_present, confirmation_code: be_present, transmitted_at: nil)
          expect(response).to redirect_to(activities_flow_success_path)
        end

        it "leaves the invitation usable when consent is missing" do
          expect { patch :update }.not_to have_enqueued_job(ActivityFlowTransmitterJob)

          expect(invitation).not_to be_used
          expect(activity_flow.reload.completed_at).to be_nil
        end

        it "rolls back completion when enqueueing raises an error" do
          allow(ActivityFlowTransmitterJob).to receive(:perform_later).and_raise(ActiveJob::EnqueueError)

          expect {
            patch :update, params: { activity_flow: { consent_to_submit: "1" } }
          }.to raise_error(ActiveJob::EnqueueError)

          expect(invitation).not_to be_used
          expect(activity_flow.reload).to have_attributes(completed_at: nil, confirmation_code: nil)
        end

        context "when another session has already submitted" do
          before do
            create(:activity_flow, activity_flow_invitation: invitation, completed_at: Time.current)
          end

          it "rejects the report from a separate in-progress flow" do
            expect {
              patch :update, params: { activity_flow: { consent_to_submit: "1" } }
            }.not_to have_enqueued_job(ActivityFlowTransmitterJob)

            expect(activity_flow.reload).to have_attributes(completed_at: nil, confirmation_code: nil)
            expect(response).to redirect_to(activities_flow_expired_invitation_path(client_agency_id: "sandbox"))
          end

          context "when reuse is allowed" do
            before do
              allow(Rails.application.config.client_agencies["sandbox"])
                .to receive(:allow_activity_invitation_reuse).and_return(true)
            end

            it "still accepts another report" do
              expect {
                patch :update, params: { activity_flow: { consent_to_submit: "1" } }
              }.to have_enqueued_job(ActivityFlowTransmitterJob).with(activity_flow.id)

              expect(response).to redirect_to(activities_flow_success_path)
            end
          end
        end

        context "for Employment" do
          before do
            invitation.update!(employment_focused: true)
            activity_flow.update!(employment_focused: true)
          end

          it "consumes the invitation on submission before delivery" do
            expect {
              patch :update, params: { activity_flow: { consent_to_submit: "1" } }
            }.to have_enqueued_job(ActivityFlowTransmitterJob).with(activity_flow.id)

            expect(invitation).to be_used
            expect(activity_flow.reload.transmitted_at).to be_nil
          end
        end
      end

      it "enqueues transmission for a tokenized flow" do
        invitation = create(
          :activity_flow_invitation,
          cbv_applicant: activity_flow.cbv_applicant,
          client_agency_id: "sandbox"
        )
        activity_flow.update!(activity_flow_invitation: invitation)

        expect {
          patch :update, params: { activity_flow: { consent_to_submit: "1" } }
        }.to have_enqueued_job(ActivityFlowTransmitterJob).with(activity_flow.id)
      end

      it "enqueues transmission when the agency has no activity flow transmitter configured" do
        allow(Rails.application.config.client_agencies["sandbox"])
          .to receive(:activity_flow_transmission_method)
          .and_return(nil)
        invitation = create(
          :activity_flow_invitation,
          cbv_applicant: activity_flow.cbv_applicant,
          client_agency_id: "sandbox"
        )
        activity_flow.update!(activity_flow_invitation: invitation)

        expect {
          patch :update, params: { activity_flow: { consent_to_submit: "1" } }
        }.to have_enqueued_job(ActivityFlowTransmitterJob).with(activity_flow.id)
      end

      it "keeps generic flows on their current behavior" do
        expect {
          patch :update, params: { activity_flow: { consent_to_submit: "1" } }
        }.not_to have_enqueued_job(ActivityFlowTransmitterJob)
      end
    end
  end
end
