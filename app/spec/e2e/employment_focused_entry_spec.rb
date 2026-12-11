require "rails_helper"

RSpec.describe "Employment-focused entry navigation", :js, type: :feature do
  include E2e::TestHelpers
  include_context "activity_hub"

  let(:applicant) { create(:cbv_applicant, first_name: "Lisa", last_name: "Williams") }
  let(:invitation) { create(:activity_flow_invitation, employment_focused: true, cbv_applicant: applicant) }
  let(:reporting_for_text) {
    I18n.t("activities.reporting_for.text_html", name: "#{applicant.first_name} #{applicant.last_name}")
  }

  context "with common questions" do
    let(:questions_key) { "activities.entries.employment_focused.common_questions" }
    let(:what_is_emmy) { I18n.t("#{questions_key}.what_is_emmy.title") }
    let(:do_i_need_to_use_emmy) { I18n.t("#{questions_key}.do_i_need_to_use_emmy.title") }
    let(:what_is_emmy_body) { I18n.t("#{questions_key}.what_is_emmy.body") }
    let(:do_i_need_to_use_emmy_body) do
      I18n.t("#{questions_key}.do_i_need_to_use_emmy.body", agency_name: I18n.t("shared.agency_full_name.sandbox"))
    end

    before do
      visit activities_flow_start_path(token: invitation.auth_token, reporting_window_months: 1, reporting_window_start: "2026-09-01")
    end

    it "lets applicants open and close each answer independently" do
      verify_page(page, title: I18n.t("activities.entries.show.employment_focused.header"))

      expect(page).to have_selector("h2", text: I18n.t("activities.common_questions.heading"))
      expect(page).to have_no_text(what_is_emmy_body)
      expect(page).to have_no_text(do_i_need_to_use_emmy_body)

      click_button what_is_emmy
      expect(page).to have_text(what_is_emmy_body)
      click_button do_i_need_to_use_emmy
      expect(page).to have_text(do_i_need_to_use_emmy_body)
      expect(page).to have_text(what_is_emmy_body)
      take_percy_snapshot("Employment reporting - common questions expanded")

      click_button what_is_emmy
      expect(page).to have_no_text(what_is_emmy_body)
      expect(page).to have_text(do_i_need_to_use_emmy_body)
    end
  end

  it "routes employment-focused in-kind work through manual income and hours entry while preserving the in-kind compensation type" do
    visit activities_flow_start_path(token: invitation.auth_token, reporting_window_months: 3)

    verify_page(page, title: I18n.t("activities.entries.show.employment_focused.header"))
    expect(page).to have_text(reporting_for_text, count: 1)
    expect(page).to have_no_content(I18n.t("activities.entries.show.title", benefit: "Medicaid"))

    click_link I18n.t("activities.entries.show.employment_focused.get_started")

    verify_page(page, title: "Choose how you want to add your job")
    expect(page).to have_text(I18n.t("activities.employment.add_your_work.show.employment_focused.description"))
    expect(page).to have_text(I18n.t("activities.employment.add_your_work.show.employment_focused.options.unpaid.hint"))
    expect(page).to have_selector("fieldset legend", text: I18n.t("activities.employment.add_your_work.show.legend"))
    expect(page).to have_text(reporting_for_text, count: 1)
    choose I18n.t("activities.employment.add_your_work.show.employment_focused.options.unpaid.label"), allow_label_click: true
    click_button I18n.t("continue")
    verify_page(page, title: I18n.t("activities.employment_info.title"))
    fill_in "employment_activity_employer_name", with: "Example Employer"
    click_button I18n.t("activities.employment_info.continue")

    verify_page(page, title: I18n.t("activities.employment.month_selections.edit.title", employer_name: "Example Employer"))
    activity = invitation.activity_flows.last.employment_activities.last
    expect(activity).to be_unpaid_or_in_kind
    month = activity.activity_flow.reporting_months.first
    check I18n.l(month, format: :month_year), allow_label_click: true
    click_button I18n.t("activities.employment.month_selections.edit.continue")

    verify_page(page, title: I18n.t("activities.employment.hours_input.heading", organization: "Example Employer"))
    expect(page).to have_field("employment_activity_month_gross_income")
    expect(page).to have_field("employment_activity_month_hours")

    fill_in "employment_activity_month_gross_income", with: "125"
    fill_in "employment_activity_month_hours", with: "10"
    click_button I18n.t("activities.employment.hours_input.continue")

    verify_page(page, title: I18n.t("activities.document_uploads.new.employment_or_unpaid.title", name: "Example Employer"), skip_axe_rules: %w[heading-order])
    expect(activity.employment_activity_months.sole).to have_attributes(gross_income: 125, hours: 10)
    click_button I18n.t("activities.document_uploads.new.continue")
    click_button I18n.t("activities.document_uploads.new.empty_confirmation.continue")

    verify_page(page, title: I18n.t("activities.employment.review.title", employer_name: "Example Employer"))
    expect(page).to have_text(I18n.t("activities.employment.review.gross_income"))
    expect(page).to have_text("$125.00")
    expect(page).to have_text(I18n.t("activities.employment.additional_comments_description", agency_initials: I18n.t("shared.agency_acronym.sandbox")))
    click_button I18n.t("activities.employment.review.save")

    verify_page(page, title: I18n.t("activities.employment.add_your_work.add_jobs.header"))
    agency = Rails.application.config.client_agencies[invitation.client_agency_id]
    report = ActivityReportSerializer.new(activity.activity_flow.reload, agency).as_json
    entry = report.dig("ce_report", "activities", "employment", month.strftime("%Y-%m")).sole
    expect(entry).to include("employment_type" => "in_kind", "gross_income" => 125.0, "hours" => 10.0)

    visit edit_activities_flow_income_employment_path(id: activity)
    verify_page(page, title: I18n.t("activities.employment_info.edit_title"))
  end

  it "renders the generic entry content when not employment_focused" do
    non_employment_invitation = create(:activity_flow_invitation, employment_focused: false, cbv_applicant: applicant)
    visit activities_flow_start_path(token: non_employment_invitation.auth_token)

    verify_page(page, title: I18n.t("activities.entries.show.title", benefit: "Medicaid"))
    expect(page).to have_text(reporting_for_text, count: 1)
    expect(page).to have_no_content(I18n.t("activities.employ.show.employment_focused.header"))

    click_link I18n.t("activities.entries.show.continue")
    verify_page(page, title: I18n.t("activities.hub.title"))
    expect(page).to have_text(reporting_for_text, count: 1)
    within("[data-activity-type='employment']") { click_button I18n.t("activities.hub.add") }
    verify_page(page, title: "Choose how you want to add your work")
    expect(page).to have_text(reporting_for_text, count: 1)
    expect(page).to have_no_text("Choose how you want to add your job")
    expect(page).to have_selector("label .text-bold", text: "Enter unpaid or in-kind work", exact_text: true)
  end

  context "the add_jobs page" do
    let(:applicant) do
      create(:cbv_applicant, client_agency_id: "la_ldh", first_name: "Lisa", last_name: "Williams", date_of_birth: nil)
    end
    let(:invitation) do
      create(:activity_flow_invitation, client_agency_id: "la_ldh", employment_focused: true, cbv_applicant: applicant)
    end

    around do |ex|
      override_supported_providers([ :argyle ]) do
        e2e = E2e::MockingService.new(server_url: URI(page.server_url))
        e2e.use_recording("e2e_activity_flow", &ex)
      end
    end

    # Assumes the browser is already on the "add your work" page. Walks
    # through a single-month, manually-entered paid job and lands on the
    # add_jobs page.
    def add_manual_job(employer_name:, gross_income:, hours:, flow:)
      verify_page(page, title: I18n.t("activities.employment.add_your_work.show.employment_focused.header"))
      find("label[for='add_work_method_enter_paid_manually']").click
      click_button I18n.t("continue")

      verify_page(page, title: I18n.t("activities.employment_info.title"))
      expect(page).to have_text(reporting_for_text, count: 1)
      fill_in I18n.t("activities.employment_info.employer_name"), with: employer_name
      fill_in I18n.t("activities.employment_info.street_address"), with: "942 W Harlan Ave"
      fill_in I18n.t("activities.employment_info.city"), with: "Gainesville"
      fill_in I18n.t("activities.employment_info.state"), with: "Florida"
      find(".usa-combo-box__list-option", text: "Florida (FL)").click
      fill_in I18n.t("activities.employment_info.zip_code"), with: "32611"
      fill_in I18n.t("activities.employment_info.contact_name"), with: "Donny Spears"
      fill_in I18n.t("activities.employment_info.contact_email"), with: "donny@gainesvillewrecking.com"
      fill_in I18n.t("activities.employment_info.contact_phone_number"), with: "(415) 344-8009"
      click_button I18n.t("activities.employment_info.continue")

      month_label = I18n.l(flow.reporting_months.first, format: :month)
      verify_page(page, title: I18n.t("activities.employment.hours_input.heading", organization: employer_name))
      expect(page).to have_text(reporting_for_text, count: 1)
      fill_in I18n.t("activities.employment.hours_input.gross_income_label", month: month_label), with: gross_income
      fill_in I18n.t("activities.employment.hours_input.hours_label", month: month_label), with: hours
      click_button I18n.t("activities.employment.hours_input.continue")

      verify_page(
        page,
        title: I18n.t("activities.document_uploads.new.employment_or_unpaid.title", name: employer_name),
        skip_axe_rules: %w[heading-order]
      )
      click_button I18n.t("activities.document_uploads.new.continue")
      click_button I18n.t("activities.document_uploads.new.empty_confirmation.continue")

      verify_page(page, title: I18n.t("activities.employment.review.title", employer_name: employer_name))
      expect(page).to have_text(reporting_for_text, count: 1)
      click_button I18n.t("activities.employment.review.save")
    end

    it "lists added jobs and supports adding another job or finishing" do # rubocop:disable RSpec/ExampleLength,RSpec/MultipleExpectations
      visit activities_flow_start_path(token: invitation.auth_token, reporting_window_months: 1)
      click_link I18n.t("activities.entries.show.employment_focused.get_started")

      flow = ActivityFlow.last

      # No jobs added yet — the summary box shouldn't render
      verify_page(page, title: I18n.t("activities.employment.add_your_work.show.employment_focused.header"))
      expect(page).to have_text(reporting_for_text, count: 1)
      expect(page).to have_no_content(I18n.t("activities.employment.add_your_work.add_jobs.jobs_added_heading", count: 0))

      # --- Add the first job, landing on the add_jobs page afterward ---
      add_manual_job(employer_name: "Acme Co", gross_income: "500", hours: "40", flow: flow)

      verify_page(page, title: I18n.t("activities.employment.add_your_work.add_jobs.header"))
      expect(page).to have_text(reporting_for_text, count: 1)
      expect(page).to have_content(flow.reporting_window_display)
      expect(page).to have_content(I18n.t("activities.employment.add_your_work.add_jobs.jobs_added_heading", count: 1))
      expect(page).to have_content(I18n.t("activities.employment.add_your_work.add_jobs.job_manual", name: "Acme Co"))

      # --- Submitting without selecting an option shows an error and stays on the page ---
      click_button I18n.t("activities.employment.add_your_work.add_jobs.submit")
      expect(page).to have_content(I18n.t("shared.next_path.notice_no_answer"))
      verify_page(page, title: I18n.t("activities.employment.add_your_work.add_jobs.header"))
      expect(page).to have_text(reporting_for_text, count: 1)
      take_percy_snapshot("Employment reporting - missing add another job answer")

      # --- Answering "yes" returns to the add-your-work page to add another job ---
      find("label[for='additional_jobs_true']").click
      click_button I18n.t("activities.employment.add_your_work.add_jobs.submit")
      verify_page(page, title: I18n.t("activities.employment.add_your_work.show.employment_focused.header"))
      expect(page).to have_text(reporting_for_text, count: 1)

      # --- Add a second job, landing back on the add_jobs page with both jobs listed ---
      # The review lists newest jobs first. Give the two jobs different times in replay mode.
      Timecop.freeze(1.second.from_now) do
        add_manual_job(employer_name: "Beta Staffing", gross_income: "300", hours: "20", flow: flow)
      end

      verify_page(page, title: I18n.t("activities.employment.add_your_work.add_jobs.header"))
      expect(page).to have_text(reporting_for_text, count: 1)
      expect(page).to have_content(I18n.t("activities.employment.add_your_work.add_jobs.jobs_added_heading", count: 2))
      expect(page).to have_content(I18n.t("activities.employment.add_your_work.add_jobs.job_manual", name: "Acme Co"))
      expect(page).to have_content(I18n.t("activities.employment.add_your_work.add_jobs.job_manual", name: "Beta Staffing"))

      # --- Answering "no" finishes and returns to the employment-focused review page ---
      find("label[for='additional_jobs_false']").click
      click_button I18n.t("activities.employment.add_your_work.add_jobs.submit")
      expect(page).to have_text(reporting_for_text, count: 1)
      verify_page(page, title: I18n.t("activities.activities.employment_focused_review.header"))
      expect(flow.reload.identity).to be_nil
      expect(applicant.reload.date_of_birth).to be_nil
      expect(page).to have_content(
        I18n.t("activities.activities.employment_focused_review.employment_header", count: 1, employer_name: "Beta Staffing")
      )
      expect(page).to have_content(
        I18n.t("activities.activities.employment_focused_review.employment_header", count: 2, employer_name: "Acme Co")
      )
    end
  end
end
