require "rails_helper"

RSpec.describe Activities::SubmitController, type: :controller do
  include_context "activity_hub"

  render_views

  let(:identity) do
    create(
      :identity,
      activity_flows_count: 0,
      first_name: "Synthetic",
      last_name: "Identity"
    )
  end
  let(:cbv_applicant) do
    create(
      :cbv_applicant,
      first_name: "Jordan",
      middle_name: nil,
      last_name: "Taylor"
    )
  end
  let(:activity_flow) do
    create(
      :activity_flow,
      cbv_applicant: cbv_applicant,
      identity: identity,
      volunteering_activities_count: 0,
      work_program_activities_count: 0,
      education_activities_count: 0,
      employment_activities_count: 0,
      reporting_window_months: 2
    )
  end
  let(:frozen_time) { Time.zone.local(2025, 12, 1, 12, 0, 0) }
  let(:test_confirmation_code) { "SANDBOX123" }

  around do |example|
    Timecop.freeze(frozen_time) { example.run }
  end

  before do
    session[:flow_id] = activity_flow.id
    session[:flow_type] = :activity
  end

  describe "GET #show" do
    context "with a used invitation" do
      let(:invitation) { create(:activity_flow_invitation, cbv_applicant: cbv_applicant) }

      before do
        allow(Rails.application.config.client_agencies["sandbox"])
          .to receive(:allow_activity_invitation_reuse).and_return(false)
        activity_flow.update!(activity_flow_invitation: invitation, completed_at: Time.current, confirmation_code: test_confirmation_code)
      end

      it "keeps the submitted report downloadable in the existing session" do
        get :show, format: :pdf

        expect(response).to have_http_status(:ok)
        expect(extract_pdf_text(response)).to include(test_confirmation_code)
      end
    end

    it "renders successfully" do
      get :show

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("activities.submit.title"))
    end

    it "prevents the PDF response from being cached" do
      get :show, format: :pdf

      expect(response.headers["Cache-Control"]).to include("no-store")
      expect(response.headers["Pragma"]).to eq("no-cache")
      expect(response.headers["Expires"]).to eq("#{1.year.ago}")
    end

    context "with a manual education term" do
      let(:education) do
        create(:education_activity, activity_flow: activity_flow, data_source: :fully_self_attested,
          school_name: "Manual University", self_attested_term_start: activity_flow.reporting_months.first - 1.month,
          self_attested_term_end: activity_flow.reporting_months.last + 1.month,
          self_attested_enrollment_status: "less_than_half_time", credit_hours: 3.5)
      end

      before { education }

      it "renders the term, enrollment status, and fractional credits in the PDF" do
        get :show, format: :pdf

        pdf_text = extract_pdf_text(response)
        expect(response).to have_http_status(:ok)
        # PDF extraction can interleave neighboring table cells when the term wraps.
        expect(pdf_text).to include(I18n.t("activities.education.add_your_term.edit.enrollment_status_options.less_than_half_time"))
        expect(pdf_text).to include(ApplicationHelper.format_decimal_amount(education.credit_hours).to_s)
      end

      context "with full-time enrollment" do
        before { education.update!(self_attested_enrollment_status: "full_time", credit_hours: nil) }

        it "renders enrollment when credits are not applicable" do
          get :show, format: :pdf

          expect(extract_pdf_text(response)).to include(I18n.t("activities.education.add_your_term.edit.enrollment_status_options.full_time"))
        end
      end
    end

    context "with Employment-focused in-kind work" do
      let(:employment) do
        create(:employment_activity, activity_flow: activity_flow, compensation_type: :unpaid_or_in_kind)
      end

      before do
        activity_flow.update!(employment_focused: true)
        create(:employment_activity_month, employment_activity: employment,
          month: activity_flow.reporting_months.first, hours: 10, gross_income: 125)
      end

      it "keeps income in the existing PDF layout" do
        get :show, format: :pdf

        expect(extract_pdf_text(response)).to include(I18n.t("activities.summary.employment.gross_income"), "$125.00")
      end
    end

    it "omits gross income for unpaid or in-kind employment in the PDF" do
      employment = create(
        :employment_activity,
        activity_flow: activity_flow,
        employer_name: "Example Nonprofit",
        compensation_type: :unpaid_or_in_kind
      )
      create(:employment_activity_month, employment_activity: employment, month: activity_flow.reporting_months.first.beginning_of_month, hours: 40, gross_income: 0)

      get :show, format: :pdf

      pdf_text = extract_pdf_text(response)
      expect(pdf_text).to include("Example Nonprofit")
      expect(pdf_text).not_to include(I18n.t("activities.summary.employment.gross_income"))
    end

    it "renders the submitted activity summaries and details from the approved design" do
      activity_flow.update!(completed_at: frozen_time, confirmation_code: test_confirmation_code)
      employment = create(
        :employment_activity,
        activity_flow: activity_flow,
        employer_name: "Garden State Market",
        contact_phone_number: "2255550199",
        additional_comments: "My schedule changed in November"
      )
      create(:employment_activity_month, employment_activity: employment, month: activity_flow.reporting_months.first, hours: 12, gross_income: 240)
      education = create(
        :education_activity,
        :with_self_attested_term,
        activity_flow: activity_flow,
        school_name: "Bayou College",
        education_type: "college_or_university",
        contact_title: "Registrar",
        credit_hours: 3
      )
      volunteering = create(
        :volunteering_activity,
        activity_flow: activity_flow,
        organization_name: "Food Pantry",
        street_address: "456 Service Road",
        additional_comments: "Food pantry schedule attached",
        hours: 5
      )
      volunteering.document_uploads.attach(
        io: StringIO.new("synthetic document"),
        filename: "Volunteer Log.pdf",
        content_type: "application/pdf"
      )
      create(
        :work_program_activity,
        activity_flow: activity_flow,
        program_name: "Career Prep",
        organization_address: "123 Main St",
        hours: 8
      )

      get :show, format: :pdf

      expect(response).to have_http_status(:ok)
      expect(response.header["Content-Type"]).to include("pdf")
      pdf_text = extract_pdf_text(response)
      expect(pdf_text).to match(/Emmy Community Engagement\s+Test Agency/)
      expect(pdf_text).to include("Client and report information: Jordan Taylor")
      expect(pdf_text).to include("Food Pantry")
      expect(pdf_text).to include("Career Prep")
      expect(pdf_text).to include("Garden State Market")
      expect(pdf_text).to include("(225) 555-0199")
      expect(pdf_text).to include("Bayou College")
      expect(pdf_text).to include("Volunteer Log.pdf")
      expect(pdf_text).to include(test_confirmation_code)
      expect(pdf_text).to include("December 1, 2025 12:00:00 UTC")
      expect(pdf_text).to include(
        I18n.t("activities.submit.pdf.school_contact_name"),
        I18n.t("activities.submit.pdf.school_contact_email"),
        I18n.t("activities.submit.pdf.school_contact_phone_number")
      )
      expect(pdf_text.scan("Organization contact name").size).to eq(2)
      expect(pdf_text.scan("Organization contact email").size).to eq(2)
      expect(pdf_text.scan("Organization contact phone number").size).to eq(2)
      expect(pdf_text.index("Food pantry schedule attached")).to be < pdf_text.index("456 Service Road")
    end

    context "with an uploaded employment document" do
      before do
        activity_flow.update!(confirmation_code: test_confirmation_code)
        employment = create(
          :employment_activity,
          activity_flow: activity_flow,
          employer_name: "Garden State Market"
        )
        employment.document_uploads.attach(
          io: StringIO.new("synthetic document"),
          filename: "Shift Log.pdf",
          content_type: "application/pdf"
        )
      end

      it "renders the caseworker PDF when requested in an internal environment" do
        allow(controller).to receive(:internal_environment?).and_return(true)

        get :show, format: :pdf, params: { is_caseworker: "true" }

        expect(extract_pdf_text(response)).to include(
          "#{test_confirmation_code}_employment_shift_log.pdf"
        )
      end

      it "renders the client PDF when explicitly requested in an internal environment" do
        allow(controller).to receive(:internal_environment?).and_return(true)

        get :show, format: :pdf, params: { is_caseworker: "false" }

        expect(extract_pdf_text(response)).to include("Shift Log.pdf")
      end

      it "renders the client PDF outside an internal environment" do
        allow(controller).to receive(:internal_environment?).and_return(false)

        get :show, format: :pdf, params: { is_caseworker: "true" }

        expect(extract_pdf_text(response)).to include("Shift Log.pdf")
      end
    end

    it "uses the remaining summary overflow page for details" do
      employment = create(:employment_activity, activity_flow: activity_flow, employer_name: "Garden State Market")
      activity_flow.reporting_months.each do |month|
        create(:employment_activity_month, employment_activity: employment, month: month, hours: 12, gross_income: 240)
      end

      education = create(
        :education_activity,
        activity_flow: activity_flow,
        data_source: :partially_self_attested,
        status: :succeeded,
        school_name: nil,
        additional_comments: "This schedule covers both institutions"
      )
      3.times do |index|
        education.document_uploads.attach(
          io: StringIO.new("synthetic document"),
          filename: "Enrollment record #{index + 1}.pdf",
          content_type: "application/pdf"
        )
      end
      activity_flow.reporting_months.each_with_index do |month, index|
        create(
          :nsc_enrollment_term,
          :less_than_half_time,
          education_activity: education,
          school_name: "School #{index + 1}",
          term_begin: month.beginning_of_month,
          term_end: month.end_of_month,
          credit_hours: 3
        )
      end

      get :show, format: :pdf

      pages = PDF::Reader.new(StringIO.new(response.body)).pages
      last_summary_page = pages.reverse.find { |page| page.text.include?("Enrollment record 3.pdf") }
      expect(last_summary_page&.text).to include(
        "Enrollment record 3.pdf",
        "Employment details"
      )
      education_details_text = pages.find { |page| page.text.include?("Education details") }&.text
      expect(education_details_text).to include(
        "Education details",
        "This schedule covers both institutions"
      )
    end

    it "omits contact rows that do not apply to self-employed work" do
      create(
        :employment_activity,
        activity_flow: activity_flow,
        employer_name: "Taylor Services",
        is_self_employed: true,
        street_address: "123 Main Street"
      )

      get :show, format: :pdf

      pdf_text = extract_pdf_text(response)
      expect(pdf_text).to include("Taylor Services", "123 Main Street")
      expect(pdf_text).not_to include(
        I18n.t("activities.summary.employment.contact_name"),
        I18n.t("activities.summary.employment.contact_email"),
        I18n.t("activities.summary.employment.contact_phone")
      )
    end

    it "renders community service hours from monthly records in the PDF" do
      activity_flow.update!(completed_at: frozen_time, confirmation_code: test_confirmation_code)
      volunteering = create(:volunteering_activity, activity_flow: activity_flow, organization_name: "Food Pantry", hours: nil)
      create(:volunteering_activity_month, volunteering_activity: volunteering, month: activity_flow.reporting_window_range.begin, hours: 17)
      create(:volunteering_activity_month, volunteering_activity: volunteering, month: activity_flow.reporting_window_range.begin + 1.month, hours: 19)

      get :show, format: :pdf

      pdf_text = extract_pdf_text(response)
      expect(pdf_text).to match(/Food Pantry.*October 2025\s+17.*November 2025\s+19/)
    end

    it "renders only selected work program and community service months in the PDF" do
      activity_flow.update!(completed_at: frozen_time, confirmation_code: test_confirmation_code,
        activity_flow_invitation: create(:activity_flow_invitation, cbv_applicant: cbv_applicant))
      first_month, second_month = activity_flow.reporting_months
      work_program = create(:work_program_activity, activity_flow: activity_flow, selected_months: [ first_month, second_month ])
      create(:work_program_activity_month, work_program_activity: work_program, month: first_month, hours: 5)
      create(:work_program_activity_month, work_program_activity: work_program, month: second_month, hours: 8)
      work_program.update_selected_months!([ second_month ])
      volunteering = create(:volunteering_activity, activity_flow: activity_flow, selected_months: [ second_month ])
      create(:volunteering_activity_month, volunteering_activity: volunteering, month: second_month, hours: 19)

      get :show, format: :pdf

      pdf_text = extract_pdf_text(response)
      selected_label = I18n.l(second_month, format: :month_year)
      not_provided = I18n.t("activities.submit.pdf.not_provided")
      expect(pdf_text).to include("#{selected_label} 8", "#{selected_label} 19")
      expect(pdf_text).not_to include("#{I18n.l(first_month, format: :month_year)} #{not_provided}")
    end

    context "with supplemental enrollment details" do
      let(:education) do
        create(:education_activity, activity_flow: activity_flow, data_source: :partially_self_attested, status: :succeeded)
      end
      let!(:term) do
        create(:nsc_enrollment_term, :enrolled, education_activity: education,
          supplemental_enrollment_status: "less_than_half_time", credit_hours: 3.5,
          school_certified_on: Date.new(2025, 11, 15))
      end

      it "retains the certified status and distinguishes self-attested details in the PDF" do
        get :show, format: :pdf

        text = extract_pdf_text(response)
        # PDF extraction can interleave neighboring columns between wrapped lines.
        expect(text).to match(/#{Regexp.escape(I18n.t("activities.submit.pdf.enrolled"))} \(as of .*?November 15,.*?2025\)/)
        supplemental_status = I18n.t("activities.submit.pdf.supplemental_enrollment_status", status: term.supplemental_enrollment_status_display)
        expect(text.gsub(/-\s+/, "-")).to include(supplemental_status)
        credit_hours_label = I18n.t("activities.summary.education.credit_hours").split(/(?<=-)|\s+/).map { |part| Regexp.escape(part) }.join(".*?")
        expect(text).to match(/#{credit_hours_label}/)
      end
    end

    it "renders activity-level education data for each NSC school" do
      education = create(
        :education_activity,
        activity_flow: activity_flow,
        data_source: :partially_self_attested,
        education_type: "trade_or_technical",
        status: :succeeded,
        school_name: nil,
        additional_comments: "Comment for both reported schools"
      )
      education.document_uploads.attach(
        io: StringIO.new("synthetic document"),
        filename: "Transcript.pdf",
        content_type: "application/pdf"
      )
      reporting_window = activity_flow.reporting_window_range
      create(
        :nsc_enrollment_term,
        :less_than_half_time,
        education_activity: education,
        school_name: "School A",
        term_begin: reporting_window.begin,
        term_end: reporting_window.begin.end_of_month,
        credit_hours: 3
      )
      create(
        :nsc_enrollment_term,
        education_activity: education,
        school_name: "School B",
        term_begin: reporting_window.end.beginning_of_month,
        term_end: reporting_window.end
      )

      get :show, format: :pdf

      pdf_text = extract_pdf_text(response)
      expect(pdf_text.scan("Comment for both reported schools").size).to eq(2)
      expect(pdf_text.scan("Transcript.pdf").size).to eq(2)
    end

    it "renders the approved W-2 payment details" do
      payroll_account = create_persisted_payroll_account(employment_type: "w2")
      paystub = Aggregators::ResponseObjects::Paystub.new(
        account_id: payroll_account.aggregator_account_id,
        gross_pay_amount: 800_00,
        pay_date: "2025-11-15",
        hours: nil,
        deductions: [
          Aggregators::ResponseObjects::Deduction.new(
            category: "health_insurance",
            tax: "pre_tax",
            amount: 100_00
          )
        ]
      )
      outside_reporting_window = Aggregators::ResponseObjects::Paystub.new(
        account_id: payroll_account.aggregator_account_id,
        gross_pay_amount: 999_00,
        pay_date: "2024-01-15",
        hours: 40,
        deductions: []
      )
      stub_detailed_income_report(
        payroll_account,
        employment_type: :w2,
        paystubs: [ paystub, outside_reporting_window ]
      )

      get :show, format: :pdf

      pdf_text = extract_pdf_text(response)
      expect(pdf_text).to include("Your details")
      expect(pdf_text).to include("Pay date")
      expect(pdf_text).to include("Payment before taxes (gross)")
      expect(pdf_text).to match(/Number of hours worked\s+Not provided/)
      expect(pdf_text).to include("Hourly wage: Hours paid")
      expect(pdf_text).to include("Deduction: Health insurance (pre-tax)")
      expect(pdf_text).not_to include("January 15, 2024")
    end

    it "omits mileage expenses for gig work without mileage" do
      payroll_account = create_persisted_payroll_account(employment_type: "gig", total_mileage: 0)
      paystub = Aggregators::ResponseObjects::Paystub.new(
        account_id: payroll_account.aggregator_account_id,
        gross_pay_amount: 450_00,
        pay_date: "2025-11-15"
      )
      stub_detailed_income_report(payroll_account, employment_type: :gig, paystubs: [ paystub ])

      get :show, format: :pdf

      pdf_text = extract_pdf_text(response)
      expect(pdf_text).to include("Payments from Payroll Employer")
      expect(pdf_text).to include("These were the dates that the client was paid")
      expect(pdf_text).to match(/11\/15\/2025\s*-\s*\$450\.00/)
      expect(pdf_text).not_to include("Mileage expenses")
    end

    it "omits activity sections the client did not submit" do
      activity_flow.update!(completed_at: frozen_time, confirmation_code: test_confirmation_code)
      create(:volunteering_activity, activity_flow: activity_flow, organization_name: "Food Pantry", hours: 5)

      get :show, format: :pdf

      pdf_text = extract_pdf_text(response)
      expect(pdf_text).to include("Community service summary")
      expect(pdf_text).not_to include("Employment summary")
      expect(pdf_text).not_to include("Education summary")
      expect(pdf_text).not_to include("Work program summary")
    end
  end

  def create_persisted_payroll_account(employment_type:, total_mileage: 0)
    payroll_account = create(
      :payroll_account,
      :pinwheel_fully_synced,
      flow: activity_flow,
      aggregator_account_id: "account1"
    )
    create(
      :activity_flow_employment_summary,
      activity_flow: activity_flow,
      payroll_account: payroll_account,
      employment_id: "emp1",
      selected: true,
      employer_name: "Payroll Employer",
      employment_type: employment_type,
      employment_status: "employed"
    )
    activity_flow.reporting_months.each do |month|
      create(
        :activity_flow_monthly_summary,
        activity_flow: activity_flow,
        payroll_account: payroll_account,
        employment_id: "emp1",
        month: month,
        accrued_gross_earnings_cents: 450_00,
        paychecks_count: 1,
        total_gig_hours: employment_type == "gig" ? 20 : 0,
        total_mileage: total_mileage,
        total_w2_hours: employment_type == "w2" ? 32 : 0
      )
    end
    payroll_account
  end

  def stub_detailed_income_report(payroll_account, employment_type:, paystubs:)
    employment = Aggregators::ResponseObjects::Employment.new(
      account_id: payroll_account.aggregator_account_id,
      employer_name: "Payroll Employer",
      employment_type: employment_type
    )
    income = Aggregators::ResponseObjects::Income.new(
      account_id: payroll_account.aggregator_account_id,
      pay_frequency: "weekly",
      compensation_amount: 25_00,
      compensation_unit: "hourly"
    )
    account_report = Aggregators::AggregatorReports::AggregatorReport::AccountReportStruct.new(
      nil,
      income,
      employment,
      paystubs,
      [],
      "emp1"
    )
    detailed_report = instance_double(
      Aggregators::AggregatorReports::AggregatorReport,
      has_fetched?: true,
      employments: [ employment ]
    )
    allow(detailed_report).to receive(:find_account_report)
      .with(payroll_account.aggregator_account_id)
      .and_return(account_report)
    allow(detailed_report).to receive(:find_account_reports)
      .with(payroll_account.aggregator_account_id)
      .and_return([ account_report ])
    allow(detailed_report).to receive(:monthly_summary_for_account)
      .with(payroll_account.aggregator_account_id, hash_including(employment_id_filter: "emp1"))
      .and_return({})
    allow(AggregatorReportFetcher).to receive(:new)
      .with(activity_flow)
      .and_return(instance_double(AggregatorReportFetcher, report: detailed_report))
  end
end
