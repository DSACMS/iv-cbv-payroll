require "rails_helper"

RSpec.describe 'e2e Activity Hub flow test', :js, type: :feature do
  include E2e::TestHelpers
  include_context "activity_hub"

  let(:agency_name) { I18n.t("shared.agency_full_name.sandbox") }
  let(:agency_website) { Rails.application.config.client_agencies["sandbox"].agency_contact_website }
  let(:renewal_instructions) { I18n.t("activities.success.show.head_of_household_description_html", agency_website: agency_website) }
  let(:agency_website_link_text) { Capybara.string(renewal_instructions).find("a").text }

  around do |ex|
    override_supported_providers([ :argyle ]) do
      @e2e = E2e::MockingService.new(server_url: URI(page.server_url))
      @e2e.use_recording("e2e_activity_flow", &ex)
    end
  end

  def expect_activity_edit_label(section:, translation_key:, activity_name:)
    within("[data-activity-type='#{section}']") do
      edit_link = find("a.usa-link", text: I18n.t("activities.hub.edit"), exact_text: true)

      expect(edit_link["aria-label"]).to eq(
        I18n.t(
          "activities.hub.edit_activity",
          activity_type: I18n.t(translation_key),
          activity_name: activity_name
        )
      )
    end
  end

  context "common questions" do
    let(:invitation) { create(:activity_flow_invitation, client_agency_id: "sandbox") }
    let(:requirements_question) { I18n.t("activities.hub.common_questions.requirements_title") }
    let(:income_question) { I18n.t("activities.hub.common_questions.income_title") }
    let(:required_month_count) { ActivityFlow.last.required_month_count }
    let(:requirements_body) do
      ActionController::Base.helpers.strip_tags(
        I18n.t("activities.hub.common_questions.requirements_body_html",
          count: required_month_count, required_month_count: required_month_count)
      )
    end
    let(:income_body) { I18n.t("activities.hub.common_questions.income_body") }

    def open_hub
      visit activities_flow_start_path(token: invitation.auth_token, reporting_window_months: 1)
      verify_page(page, title: I18n.t("activities.entries.show.title", benefit: I18n.t("shared.benefit.sandbox")))
      click_link I18n.t("activities.entries.show.continue")
      verify_page(page, title: I18n.t("activities.hub.title"))
    end

    it "shows the correct answers when both questions are opened" do
      open_hub

      expect(page).to have_no_text(income_body)
      click_button requirements_question
      expect(page).to have_text(requirements_body)
      click_button income_question
      expect(page).to have_text(income_body)
      expect(page).to have_text(requirements_body)
      verify_page(page, title: I18n.t("activities.hub.common_questions.heading"))
      take_percy_snapshot("Activity Hub - common questions expanded")
    end

    it "opens the review page when activities have been added" do
      open_hub
      take_percy_snapshot("Activity Hub - empty")
      activity = create(:volunteering_activity, activity_flow: ActivityFlow.last)
      activity_month = create(:volunteering_activity_month, volunteering_activity: activity, hours: 20)
      visit activities_flow_root_path
      verify_page(page, title: I18n.t("activities.hub.title"))
      expect(page).to have_content(I18n.t("activities.hub.cards.hours", count: ApplicationHelper.format_decimal_amount(activity_month.hours)))
      take_percy_snapshot("Activity Hub - community service added")

      expect(page).to have_button(I18n.t("activities.hub.review_and_submit"))
      click_button I18n.t("activities.hub.review_and_submit")
      verify_page(page, title: I18n.t("activities.summary.title"))
      expect(page).to have_selector("h1 + p",
        text: I18n.t("activities.summary.description", agency_name: I18n.t("shared.agency_full_name.sandbox")),
        exact_text: true, normalize_ws: true)
      expect(page).to have_selector("td[data-label='#{I18n.t("activities.summary.community_service.community_engagement_hours")}']",
        text: ApplicationHelper.format_decimal_amount(activity_month.hours).to_s, exact_text: true)
      take_percy_snapshot("Activity Hub - review and submit")
    end
  end

  it "completes the generic flow for all self-attestation activities" do # rubocop:disable RSpec/ExampleLength, RSpec/MultipleExpectations
    upload_path = Rails.root.join("spec/fixtures/files/document_upload.pdf")

    visit URI(root_url).request_uri

    visit activities_flow_entry_path(client_agency_id: "sandbox") # This would normally be inferred
    verify_page(page, title: I18n.t("activities.entries.show.title", benefit: "Medicaid"))
    take_percy_snapshot("Community Engagement - entry")
    click_link I18n.t("activities.entries.show.continue")

    verify_page(page, title: I18n.t("activities.hub.title"))
    flow = ActivityFlow.last

    # Add a Community Service activity
    within("[data-activity-type='community_service']") do
      add_button = find("button", text: I18n.t("activities.hub.add"), exact_text: true)

      expect(add_button["aria-label"]).to eq(
        I18n.t("activities.hub.add_activity", activity_type: I18n.t("activities.community_service.title"))
      )

      add_button.click
    end
    verify_page(page, title: I18n.t("activities.community_service.new_title"))
    organization_field = find_field(I18n.t("activities.community_service.organization_name"))
    expect(organization_field[:required]).to be_truthy
    take_percy_snapshot("Community service - organization details")
    click_button I18n.t("activities.community_service.continue")
    verify_page(page, title: I18n.t("activities.community_service.new_title"))
    expect(page).to have_selector("#volunteering_activity_organization_name_error",
      text: I18n.t("activerecord.errors.models.volunteering_activity.attributes.organization_name.blank"))
    take_percy_snapshot("Community service - missing organization")
    fill_in I18n.t("activities.community_service.organization_name"), with: "Helping Hands"
    fill_in I18n.t("activities.community_service.street_address"), with: "123 Main St"
    fill_in I18n.t("activities.community_service.city"), with: "Springfield"
    fill_in I18n.t("activities.community_service.state"), with: "Illinois"
    find(".usa-combo-box__list-option", text: "Illinois (IL)").click
    fill_in I18n.t("activities.community_service.zip_code"), with: "62701"
    fill_in I18n.t("activities.community_service.coordinator_name"), with: "Jane Doe"
    fill_in I18n.t("activities.community_service.coordinator_email"), with: "jane@example.com"
    click_button I18n.t("activities.community_service.continue")

    verify_page(page, title: I18n.t("activities.community_service.hours_input.heading",
      month: I18n.l(flow.reporting_months.first, format: :month_year), organization: "Helping Hands"))
    take_percy_snapshot("Community service - monthly hours")
    fill_in I18n.t("activities.community_service.hours_input.hours_label", month: I18n.l(flow.reporting_months.first, format: :month_year)), with: "20"
    click_button I18n.t("activities.community_service.hours_input.continue")

    verify_page(page, title: I18n.t("activities.community_service.hours_input.heading",
      month: I18n.l(flow.reporting_months.second, format: :month_year), organization: "Helping Hands"))
    fill_in I18n.t("activities.community_service.hours_input.hours_label", month: I18n.l(flow.reporting_months.second, format: :month_year)), with: "10"
    click_button I18n.t("activities.community_service.hours_input.continue")

    verify_page(page, title: I18n.t("activities.document_uploads.new.title", name: "Helping Hands"))
    attach_file I18n.t("activities.document_uploads.new.input_label"), upload_path, make_visible: true

    expect(page).to have_selector("h3", text: I18n.t("activities.document_uploads.selected_uploads.uploaded_count", document_count: 1))
    expect(page).to have_content("document_upload.pdf")
    take_percy_snapshot("Document upload - file attached")
    click_button I18n.t("activities.document_uploads.new.continue")

    # Review page
    verify_page(page, title: I18n.t("activities.community_service.review.title", organization_name: "Helping Hands"))
    expect(page).to have_content "123 Main St, Springfield, IL"
    expect(page).to have_content "Jane Doe"
    expect(page).to have_content "jane@example.com"
    take_percy_snapshot("Community service - review")
    click_button I18n.t("activities.community_service.review.save")

    verify_page(page, title: I18n.t("activities.hub.title"))
    expect(page).to have_content "Helping Hands"
    expect(page).to have_selector("p", text: "#{I18n.t("activities.hub.empty_state_reporting_period_label")} #{flow.reporting_window_display}", normalize_ws: true)
    expect(page).to have_selector("p", text: "#{I18n.t("activities.hub.months_required_label")} #{I18n.t("activities.hub.months_required_any", count: flow.required_month_count)}", normalize_ws: true)

    # Add a Work Program activity
    within("[data-activity-type='work_programs']") do
      click_button I18n.t("activities.hub.add")
    end
    verify_page(page, title: I18n.t("activities.work_programs.new.title"))
    take_percy_snapshot("Work program - program details")
    fill_in I18n.t("activities.work_programs.form.organization_name"), with: "Career Center"
    fill_in I18n.t("activities.work_programs.form.program_name"), with: "Resume Workshop"
    fill_in I18n.t("activities.work_programs.form.street_address"), with: "123 Main St"
    fill_in I18n.t("activities.work_programs.form.city"), with: "Baton Rouge"
    fill_in I18n.t("activities.work_programs.form.state"), with: "Louisiana"
    fill_in I18n.t("activities.work_programs.form.zip_code"), with: "70801"
    fill_in I18n.t("activities.work_programs.form.contact_name"), with: "Jane Trainer"
    fill_in I18n.t("activities.work_programs.form.contact_email"), with: "jane@example.com"
    click_button I18n.t("activities.work_programs.form.continue")

    verify_page(page, title: I18n.t("activities.work_programs.hours_input.heading",
      month: I18n.l(flow.reporting_months.first, format: :month_year),
      organization: "Resume Workshop"))
    take_percy_snapshot("Work program - monthly hours")
    fill_in I18n.t("activities.work_programs.hours_input.hours_label", month: I18n.l(flow.reporting_months.first, format: :month_year)), with: "6"
    click_button I18n.t("activities.work_programs.hours_input.continue")

    verify_page(page, title: I18n.t("activities.work_programs.hours_input.heading",
      month: I18n.l(flow.reporting_months.second, format: :month_year),
      organization: "Resume Workshop"))
    fill_in I18n.t("activities.work_programs.hours_input.hours_label", month: I18n.l(flow.reporting_months.second, format: :month_year)), with: "4"
    click_button I18n.t("activities.work_programs.hours_input.continue")

    verify_page(
      page,
      title: I18n.t("activities.document_uploads.new.title", name: "Resume Workshop")
    )
    attach_file I18n.t("activities.document_uploads.new.input_label"), upload_path, make_visible: true
    click_button I18n.t("activities.document_uploads.new.continue")
    verify_page(page, title: I18n.t("activities.work_programs.review.title", program_name: "Resume Workshop"))
    take_percy_snapshot("Work program - review")
    click_button I18n.t("activities.work_programs.review.save")
    verify_page(page, title: I18n.t("activities.hub.title"))
    expect(page).to have_content "Resume Workshop"

    add_self_attested_employment_activity

    # Verify that the hub has the self-attested Employment activity
    expect(page).to have_content "Gainesville Wrecking"
    expect(page).to have_content I18n.t("activities.hub.cards.gross_income", amount: "$500.00")
    expect(page).to have_content I18n.t("activities.hub.cards.hours", count: 40)

    # Verify that the hub has the Community Service activity
    expect(page).to have_content I18n.t("activities.hub.title")
    expect(page).to have_content "Helping Hands"
    expect(page).to have_content I18n.t("activities.hub.cards.hours", count: 20)
    expect(page).to have_content I18n.t("activities.hub.cards.hours", count: 10)

    # Verify that the hub has the Work Programs activity
    expect(page).to have_content "Resume Workshop"
    expect(page).to have_content I18n.t("activities.hub.cards.hours", count: 6)
    expect(page).to have_content I18n.t("activities.hub.cards.hours", count: 4)

    expect_activity_edit_label(
      section: "community_service",
      translation_key: "activities.community_service.title",
      activity_name: "Helping Hands"
    )
    expect_activity_edit_label(
      section: "work_programs",
      translation_key: "activities.work_programs.title",
      activity_name: "Resume Workshop"
    )
    expect_activity_edit_label(
      section: "employment",
      translation_key: "activities.employment.title",
      activity_name: "Gainesville Wrecking"
    )

    click_button I18n.t("activities.hub.review_and_submit")
    verify_page(page, title: I18n.t("activities.summary.title"))

    volunteering = flow.volunteering_activities.last
    work_program = flow.work_program_activities.last

    expect(page).to have_content volunteering.organization_name
    expect(page).to have_content volunteering.formatted_address
    expect(page).to have_content volunteering.coordinator_name
    expect(page).to have_content volunteering.coordinator_email
    expect(page).to have_content I18n.l(flow.reporting_months.first, format: :month_year)
    expect(page).to have_content I18n.l(flow.reporting_months.second, format: :month_year)
    expect(page).to have_content work_program.program_name
    expect(page).to have_content "Gainesville Wrecking"
    expect(page).to have_content "Donny Spears"
    expect(page).to have_content "$500.00"
    take_percy_snapshot("Community Engagement - review with multiple activity types")

    # /activities/summary
    click_button I18n.t("activities.summary.submit", agency_name: I18n.t("shared.agency_full_name.sandbox"))
    verify_page(page, title: I18n.t("activities.summary.title"))
    expect(page).to have_content I18n.t("activities.submit.consent_required")
    take_percy_snapshot("Community Engagement - missing consent")
    find("label[for='activity_flow_consent_to_submit']").click
    click_button I18n.t("activities.summary.submit", agency_name: I18n.t("shared.agency_full_name.sandbox"))

    # /activities/success
    verify_page(page, title: I18n.t("activities.success.show.title", agency_name: agency_name))
    expect(page).to have_content I18n.t("activities.success.show.download_pdf")
    take_percy_snapshot("Community Engagement - confirmation")
  end

  def add_self_attested_employment_activity
    within("[data-activity-type='employment']") { click_button I18n.t("activities.hub.add") }
    verify_page(page, title: I18n.t("activities.employment.add_your_work.show.header"))
    take_percy_snapshot("Community Engagement - add work")
    find("label[for='add_work_method_enter_paid_manually']").click
    click_button I18n.t("continue")
    verify_page(page, title: I18n.t("activities.employment_info.title"))
    fill_in I18n.t("activities.employment_info.employer_name"), with: "Gainesville Wrecking"
    fill_in I18n.t("activities.employment_info.street_address"), with: "942 W Harlan Ave"
    fill_in I18n.t("activities.employment_info.city"), with: "Gainesville"
    fill_in I18n.t("activities.employment_info.state"), with: "Florida"
    find(".usa-combo-box__list-option", text: "Florida (FL)").click
    fill_in I18n.t("activities.employment_info.zip_code"), with: "32611"
    fill_in I18n.t("activities.employment_info.contact_name"), with: "Donny Spears"
    fill_in I18n.t("activities.employment_info.contact_email"), with: "donny@gainesvillewrecking.com"
    fill_in I18n.t("activities.employment_info.contact_phone_number"), with: "(415) 344-8009"
    click_button I18n.t("activities.employment_info.continue")

    flow = ActivityFlow.last
    employer_name = "Gainesville Wrecking"
    total_months = flow.reporting_months.length
    flow.reporting_months.each_with_index do |month, index|
      month_name = I18n.l(month, format: :month)
      # The employment hours_input heading doesn't include the month (unlike
      # community_service/work_programs), so verify_page's title check can't
      # tell this page apart from the previous month's page. Wait for the
      # month indicator, which does change, to make sure we're actually on
      # the new page before verify_page runs its axe check.
      expect(page).to have_content(
        I18n.t("activities.employment.hours_input.month_indicator", current: index + 1, total: total_months)
      )
      verify_page(page, title: I18n.t(
        "activities.employment.hours_input.heading",
        organization: employer_name
      ))
      fill_in I18n.t("activities.employment.hours_input.gross_income_label", month: month_name), with: "500"
      fill_in I18n.t("activities.employment.hours_input.hours_label", month: month_name), with: "40"
      click_button I18n.t("activities.employment.hours_input.continue")
    end

    verify_page(
      page,
      title: I18n.t("activities.document_uploads.new.title", name: employer_name)
    )
    click_button I18n.t("activities.document_uploads.new.continue")

    # Review page
    verify_page(page, title: I18n.t("activities.employment.review.title", employer_name: employer_name))
    click_button I18n.t("activities.employment.review.save")

    verify_page(page, title: I18n.t("activities.hub.title"))
  end


  it "completes the generic flow for the income activity" do
    allow(EventTrackingJob).to receive(:perform_later).and_call_original
    visit URI(root_url).request_uri

    visit activities_flow_entry_path(client_agency_id: "sandbox") # This would normally be inferred
    verify_page(page, title: I18n.t("activities.entries.show.title", benefit: "Medicaid"))
    click_link I18n.t("activities.entries.show.continue")

    verify_page(page, title: I18n.t("activities.hub.title"))

    # Add an Employment activity
    within("[data-activity-type='employment']") do
      click_button I18n.t("activities.hub.add")
    end
    verify_page(page, title: I18n.t("activities.employment.add_your_work.show.header"))
    find("label[for='add_work_method_connect_automatically']").click
    click_button I18n.t("continue")
    verify_page(page, title: I18n.t("activities.income.employer_searches.show.header"))
    take_percy_snapshot("Community Engagement - employer search")
    click_link I18n.t("activities.activity_header_component.exit")
    within("#exit-confirmation-modal") do
      expect(page).to have_button(I18n.t("activities.activity_header_component.modal.back_button"))
      take_percy_snapshot("Community Engagement - exit confirmation")
      click_button I18n.t("activities.activity_header_component.modal.back_button")
    end
    expect(page).to have_no_selector("#exit-confirmation-modal.is-visible")
    click_link I18n.t("activities.activity_header_component.exit")
    within("#exit-confirmation-modal") do
      click_link I18n.t("activities.activity_header_component.modal.exit_link")
    end
    verify_page(page, title: I18n.t("activities.hub.title"))
    visit activities_flow_income_employer_search_path
    verify_page(page, title: I18n.t("activities.income.employer_searches.show.header"))
    @e2e.replay_modal_callbacks(page.driver.browser) do
      click_button "Paychex"
      click_button I18n.t("activities.income.employer_searches.payroll_consent.continue")
    end
    @e2e.record_modal_callbacks(page.driver.browser) do
      argyle_container = find("div[id*=\"argyle-link-root\"]", visible: :all)
      page.within(argyle_container.shadow_root) do
        find('[name="username"]', wait: 10).fill_in(with: "test_1")
        find('[name="password"]').fill_in(with: "passgood")
        find('[data-hook="connect-button"]').click
        wait_for_idle(page)
        find('[name="legacy_mfa_token"]', wait: 30).fill_in(with: "8081")
        wait_for_idle(page)
        find('[data-hook="connect-button"]', wait: 30).click
      end

      # Wait for Argyle modal to disappear
      expect(page).to have_no_css("div[id*='argyle-link-root']", visible: :all, wait: 30)
    end
    # /activities/income/synchronizations
    verify_page(page, title: I18n.t("activities.income.synchronizations.show.header"), wait: 15)
    take_percy_snapshot("Community Engagement - syncing payroll")
    # /activities/income/payment_details
    @e2e.replay_webhooks
    verify_page(page, title: I18n.t("activities.income.payment_details.show.header", employer_name: ""), wait: 60)
    take_percy_snapshot("Community Engagement - pay details")
    payment_details_url = page.current_url
    click_link I18n.t("activities.activity_header_component.back")
    verify_page(page, title: I18n.t("activities.income.employer_searches.show.header"))
    visit payment_details_url
    verify_page(page, title: I18n.t("activities.income.payment_details.show.header", employer_name: ""))
    fill_in "payroll_account[additional_information]",
      with: "Some kind of additional information"
    click_button I18n.t("activities.income.payment_details.show.continue")
    verify_page(page, title: I18n.t("activities.summary.title"))

    # /activities/summary
    click_button I18n.t("activities.summary.submit", agency_name: I18n.t("shared.agency_full_name.sandbox"))
    verify_page(page, title: I18n.t("activities.summary.title"))
    expect(page).to have_content I18n.t("activities.submit.consent_required")
    find("label[for='activity_flow_consent_to_submit']").click
    click_button I18n.t("activities.summary.submit", agency_name: I18n.t("shared.agency_full_name.sandbox"))

    # /activities/success
    verify_page(page, title: I18n.t("activities.success.show.title", agency_name: agency_name))
    expect(page).to have_content I18n.t("activities.success.show.download_pdf")
    flow = ActivityFlow.last
    event_context = hash_including(cbv_flow_id: flow.id, cbv_applicant_id: flow.cbv_applicant_id, flow_type: "ce")
    expect(EventTrackingJob).to have_received(:perform_later).with(TrackEvent::ApplicantBeganLinkingEmployer, anything, event_context).once
    expect(EventTrackingJob).to have_received(:perform_later).with(TrackEvent::ApplicantViewedPaymentDetails, anything, event_context).twice
    expect(EventTrackingJob).to have_received(:perform_later).with(TrackEvent::ApplicantSavedPaymentDetails, anything, event_context).once
    expect(EventTrackingJob).to have_received(:perform_later).with(TrackEvent::EmploymentExitClicked, anything, hash_including(modal_shown: true)).twice
    expect(EventTrackingJob).to have_received(:perform_later).with(TrackEvent::EmploymentExitModalCancelled, anything, event_context).once
    expect(EventTrackingJob).to have_received(:perform_later).with(TrackEvent::EmploymentExitModalConfirmed, anything, event_context).once
    expect(EventTrackingJob).to have_received(:perform_later).with(TrackEvent::EmploymentBackClicked, anything, event_context).once
  end

  it "returns to hub with empty state for education when no records are found" do
    visit URI(root_url).request_uri

    visit activities_flow_entry_path(client_agency_id: "sandbox") # This would normally be inferred
    verify_page(page, title: I18n.t("activities.entries.show.title", benefit: "Medicaid"))
    click_link I18n.t("activities.entries.show.continue")

    verify_page(page, title: I18n.t("activities.hub.title"))

    # Add an Education activity
    within("[data-activity-type='education']") do
      click_button I18n.t("activities.hub.add")
    end
    verify_page(page, title: I18n.t("activities.education.add_your_education.show.header"))
    find("label[for='add_education_method_college_or_university']").click
    click_button I18n.t("continue")

    verify_page(page, title: I18n.t("activities.education.verify.header"))
    take_percy_snapshot("Education - verify enrollment")

    performing_active_jobs do
      click_button I18n.t("activities.education.verify.continue")
      verify_page(page, title: I18n.t("activities.education.error.header"), wait: 10) # /activities/education/error
    end
    expect(page).to have_content I18n.t("activities.education.error.enter_manually_button")
    expect(page).to have_content I18n.t("activities.education.error.retry_button")
    take_percy_snapshot("Education - enrollment lookup failed")

    expect(EducationActivity.last.education_type).to eq("college_or_university")
    click_link I18n.t("activities.education.error.enter_manually_button")
    verify_page(page, title: I18n.t("activities.education.new.title"))
    fill_in I18n.t("activities.education.new.school_name"), with: "Example College"
    click_button I18n.t("activities.education.new.continue")
    verify_page(page, title: I18n.t("activities.education.add_your_term.edit.title", school_name: "Example College"))
    expect(EducationActivity.last.data_source).to eq("fully_self_attested")
    expect(EducationActivity.last.education_type).to eq("college_or_university")

    visit activities_flow_root_path
    verify_page(page, title: I18n.t("activities.hub.title"))
    expect(page).to have_content I18n.t("activities.hub.empty.education")
  end

  it "completes the tokenized submission flow when education enrollment data exists" do
    visit URI(root_url).request_uri

    invitation = create(:activity_flow_invitation, client_agency_id: "sandbox")
    visit activities_flow_start_path(token: invitation.auth_token)
    verify_page(page, title: I18n.t("activities.entries.show.title", benefit: "Medicaid"))
    click_link I18n.t("activities.entries.show.continue")

    verify_page(page, title: I18n.t("activities.hub.title"))

    current_flow = ActivityFlow.order(created_at: :desc).first
    education_activity = create(:education_activity, activity_flow: current_flow, credit_hours: 4, additional_comments: nil)
    create(:nsc_enrollment_term, education_activity:)

    visit activities_flow_root_path
    verify_page(page, title: I18n.t("activities.hub.title"))
    expect(page).to have_content "Test University"

    click_button I18n.t("activities.hub.review_and_submit")
    verify_page(page, title: I18n.t("activities.summary.title"))
    expect(page).to have_content "Test University"
    take_percy_snapshot("Community Engagement - review with education")

    click_button I18n.t("activities.summary.submit", agency_name: I18n.t("shared.agency_full_name.sandbox"))
    expect(page).to have_selector(".usa-checkbox > .usa-error-message", text: I18n.t("activities.submit.consent_required"))
    verify_page(page, title: I18n.t("activities.summary.title"))
    verify_consent_error_in_view(checkbox_id: "activity_flow_consent_to_submit")
    expect(page).to have_no_selector(".usa-alert--error")
    find("label[for='activity_flow_consent_to_submit']").click
    click_button I18n.t("activities.summary.submit", agency_name: I18n.t("shared.agency_full_name.sandbox"))

    verify_page(page, title: I18n.t("activities.success.show.title", agency_name: agency_name))
    expect(page.evaluate_script("window.scrollY")).to eq(0)
    expect(page).to have_text(I18n.t("activities.success.show.subheading"))
    expect(page).to have_link(I18n.t("activities.success.show.download_pdf"), href: activities_flow_submit_path(format: :pdf))
    expect(page).to have_selector("p", text: I18n.t("activities.success.show.next_steps_description", agency_name: agency_name), exact_text: true, normalize_ws: true)
    expect(page).to have_selector("h3", text: I18n.t("activities.success.show.head_of_household_title"))
    expect(page).to have_text(I18n.t("activities.success.show.household_member_description", agency_name: agency_name))
    expect(page).to have_link(agency_website_link_text, href: agency_website)
  end

  it "shows less-than-half-time education enrollment on the hub" do
    visit URI(root_url).request_uri
    visit activities_flow_entry_path(client_agency_id: "sandbox")
    verify_page(page, title: I18n.t("activities.entries.show.title", benefit: "Medicaid"))
    click_link I18n.t("activities.entries.show.continue")
    verify_page(page, title: I18n.t("activities.hub.title"))

    current_flow = ActivityFlow.order(created_at: :desc).first
    education_activity = create(
      :education_activity,
      activity_flow: current_flow,
      data_source: :partially_self_attested
    )
    create(
      :nsc_enrollment_term,
      :less_than_half_time,
      education_activity: education_activity,
      credit_hours: 4,
      term_begin: current_flow.reporting_months.first.beginning_of_month,
      term_end: current_flow.reporting_months.first.end_of_month
    )

    visit activities_flow_root_path
    verify_page(page, title: I18n.t("activities.hub.title"))
    expect(page).to have_content "Test University"
    expect(page).to have_content(
      I18n.t(
        "activities.hub.cards.enrollment_status",
        status: I18n.t("components.enrollment_term_table_component.status.less_than_half_time")
      )
    )
    expect(page).to have_no_content I18n.t("activities.hub.cards.credit_hours", amount: 4)
    expect(page).to have_no_content I18n.t("activities.hub.cards.hours", count: 52)
  end

  it "supports editing a community service activity through the full flow" do # rubocop:disable RSpec/ExampleLength
    upload_path = Rails.root.join("spec/fixtures/files/document_upload.pdf")

    visit URI(root_url).request_uri
    visit activities_flow_entry_path(client_agency_id: "sandbox")
    click_link I18n.t("activities.entries.show.continue")
    verify_page(page, title: I18n.t("activities.hub.title"))

    flow = ActivityFlow.last
    month1 = flow.reporting_months.first
    month2 = flow.reporting_months.second
    month1_label = I18n.l(month1, format: :month_year)
    month2_label = I18n.l(month2, format: :month_year)

    # --- Step 1: Create a new CS activity ---
    within("[data-activity-type='community_service']") do
      click_button I18n.t("activities.hub.add")
    end
    verify_page(page, title: I18n.t("activities.community_service.new_title"))
    fill_in I18n.t("activities.community_service.organization_name"), with: "Helping Hands"
    fill_in I18n.t("activities.community_service.street_address"), with: "123 Main St"
    fill_in I18n.t("activities.community_service.city"), with: "Springfield"
    fill_in I18n.t("activities.community_service.state"), with: "Illinois"
    find(".usa-combo-box__list-option", text: "Illinois (IL)").click
    fill_in I18n.t("activities.community_service.zip_code"), with: "62701"
    fill_in I18n.t("activities.community_service.coordinator_name"), with: "Jane Doe"
    fill_in I18n.t("activities.community_service.coordinator_email"), with: "jane@example.com"
    click_button I18n.t("activities.community_service.continue")

    # Hours input month 1
    verify_page(page, title: I18n.t("activities.community_service.hours_input.heading",
      month: month1_label, organization: "Helping Hands"))
    fill_in I18n.t("activities.community_service.hours_input.hours_label", month: month1_label), with: "20"
    click_button I18n.t("activities.community_service.hours_input.continue")

    # Hours input month 2
    verify_page(page, title: I18n.t("activities.community_service.hours_input.heading",
      month: month2_label, organization: "Helping Hands"))
    fill_in I18n.t("activities.community_service.hours_input.hours_label", month: month2_label), with: "10"
    click_button I18n.t("activities.community_service.hours_input.continue")

    # Document upload
    verify_page(
      page,
      title: I18n.t("activities.document_uploads.new.title", name: "Helping Hands")
    )
    attach_file I18n.t("activities.document_uploads.new.input_label"), upload_path, make_visible: true
    click_button I18n.t("activities.document_uploads.new.continue")

    # Review page
    verify_page(page, title: I18n.t("activities.community_service.review.title", organization_name: "Helping Hands"))
    click_button I18n.t("activities.community_service.review.save")

    verify_page(page, title: I18n.t("activities.hub.title"))
    expect(page).to have_content "Helping Hands"

    # --- Step 2: Edit the activity from the hub ---
    click_link I18n.t("activities.hub.edit")

    # Should land on review page (from_edit flow — no back, "Save changes" button)
    verify_page(page, title: I18n.t("activities.community_service.review.title", organization_name: "Helping Hands"))
    expect(page).to have_button I18n.t("activities.hub.save")

    # Edit org info from review
    edit_links = all("a", text: I18n.t("activities.hub.edit"))
    edit_links.first.click

    verify_page(page, title: I18n.t("activities.community_service.edit_title"))
    fill_in I18n.t("activities.community_service.organization_name"), with: "Updated Org"
    click_button I18n.t("activities.hub.save")

    # Should return directly to review with updated data
    verify_page(page, title: I18n.t("activities.community_service.review.title", organization_name: "Updated Org"))
    expect(page).to have_button I18n.t("activities.hub.save")

    # --- Step 3: Edit a single month from the review page ---
    # Click Edit on month 1 — should go to hours input and return directly to review
    edit_links = all("table a", text: I18n.t("activities.community_service.review.edit"))
    edit_links.first.click

    verify_page(page, title: I18n.t("activities.community_service.hours_input.heading",
      month: month1_label, organization: "Updated Org"))
    fill_in I18n.t("activities.community_service.hours_input.hours_label", month: month1_label), with: "30"
    click_button I18n.t("activities.hub.save")

    # Should go directly back to review, NOT to month 2
    verify_page(page, title: I18n.t("activities.community_service.review.title", organization_name: "Updated Org"))
    expect(page).to have_content "30"

    # --- Step 4: Validation guard — cannot set all months to 0 from review ---
    # First, set month 2 to 0 via edit from review
    edit_links = all("table a", text: I18n.t("activities.community_service.review.edit"))
    edit_links.last.click

    verify_page(page, title: I18n.t("activities.community_service.hours_input.heading",
      month: month2_label, organization: "Updated Org"))
    fill_in I18n.t("activities.community_service.hours_input.hours_label", month: month2_label), with: "0"
    click_button I18n.t("activities.hub.save")

    # Should succeed — month 1 still has 30 hours
    verify_page(page, title: I18n.t("activities.community_service.review.title", organization_name: "Updated Org"))

    # Now try to set month 1 to 0 — should fail validation
    edit_links = all("table a", text: I18n.t("activities.community_service.review.edit"))
    edit_links.first.click

    verify_page(page, title: I18n.t("activities.community_service.hours_input.heading",
      month: month1_label, organization: "Updated Org"))
    fill_in I18n.t("activities.community_service.hours_input.hours_label", month: month1_label), with: "0"
    click_button I18n.t("activities.hub.save")

    # Should stay on hours input with an error
    expect(page).to have_selector(".usa-error-message", text: I18n.t("activities.community_service.hours_input.field_error"))
    expect(page).to have_no_selector(".usa-alert--error")

    # Fix it — set to a valid value and save
    fill_in I18n.t("activities.community_service.hours_input.hours_label", month: month1_label), with: "5"
    click_button I18n.t("activities.hub.save")

    # Back to review, then save to hub
    verify_page(page, title: I18n.t("activities.community_service.review.title", organization_name: "Updated Org"))
    click_button I18n.t("activities.hub.save")

    verify_page(page, title: I18n.t("activities.hub.title"))
    expect(page).to have_content "Updated Org"
  end

  it "blocks activity hub access when not enabled" do
    stub_environment_variable("ACTIVITY_HUB_ENABLED", nil) do
      visit activities_flow_root_path
      expect(page).to have_content(I18n.t("pages.home.header"))
      visit new_activities_flow_community_service_path
      expect(page).to have_content(I18n.t("pages.home.header"))
    end
  end
end
